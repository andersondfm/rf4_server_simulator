package gameserver

import (
	"context"
	"errors"
	"sort"
	"strings"
	"time"

	"rf4server/internal/proto"
)

// The assistant is a virtual contact, not a player account or an administrator.
const fishQueryContactUID int64 = 2147483647
const fishQueryContactName = "查鱼助手"

func hSocialMembers(ctx *Ctx) ([]byte, bool) {
	s := ctx.Sess.Srv
	level, channel := s.currentLevel(ctx.Sess.Userid), sessChannel(ctx.Sess).Name
	ids := []uint32{uint32(fishQueryContactUID), uint32(gearAssistantUID)}
	seen := map[int64]bool{fishQueryContactUID: true, gearAssistantUID: true}
	for _, peer := range s.locationPeers(level, channel) {
		if peer != nil && !peer.Closed() && peer.Userid > 0 && !seen[peer.Userid] {
			ids = append(ids, uint32(peer.Userid))
			seen[peer.Userid] = true
		}
	}
	sort.Slice(ids[2:], func(i, j int) bool { return ids[i+2] < ids[j+2] })
	ctx.Log.Debug("location_chat_members", "level", level,
		"channel", channel, "player_count", len(ids)-2)
	return encodeSocialTree(ctx, proto.U32Arr(ids))
}

const fishQueryHelp = "发送：鱼名 [地图]\n例如：河鲈；河鲈 下通古斯卡河。\n鱼名支持拼音前缀，如“圆腹”或“yuanfu”；多种匹配直接取第一种。\n默认当前地图，按路亚、手杆、底钓分组推荐，每组最多三条方案（区域、鱼饵和钓法）。仅支持已核对坐标的地图；按当前条件估算理论条/小时，不含客户端等待、非实际鱼获。\n查询一般很快；复杂地图请预留约3秒，结果通过个人消息返回。\n\n" +
	"计算说明：单竿、单饵无窝料，先粗筛区域再配饵，不保证全图最优。区域估算不逐点计算水深、底质和水流。\n" +
	"水陆说明：有本图数据时做中心与四角五点粗筛，任一点有水即保留；混合格可能含陆地，不保证可达。缺少本图数据时未排除陆地。\n" +
	"理论速率不含客户端等待、占竿、搏鱼、收鱼、重抛及落水就位保护，不是实际鱼获或未来一小时预测。"
const fishQueryBudget = 3 * time.Second
const fishQueryTimeoutReply = "查询超时（计算预算3秒），请稍后重试。"

func (s *Server) fishQueryReply(ctx context.Context, sess *Session, text string) (reply string) {
	defer func() {
		if errors.Is(ctx.Err(), context.DeadlineExceeded) {
			reply = fishQueryCopyFor(s.chatLanguage()).timeout
		}
	}()
	copy := fishQueryCopyFor(s.chatLanguage())
	args := strings.Fields(text)
	if copy.isHelp(text) || len(args) == 0 {
		return copy.help
	}
	for _, prefix := range copy.queryPrefixes {
		if args[0] == prefix {
			args = args[1:]
			break
		}
	}
	if len(args) == 0 || len(args) > 2 {
		return copy.help
	}
	// The contact queries the whole species, without a trophy-grade filter.
	req := FishQueryRequest{UID: sess.Userid, Map: s.currentLevel(sess.Userid), Grade: 1}
	var err error
	req.Fish, err = s.resolveFishQuerySpecies(ctx, args[0])
	if err != nil {
		return s.localizeFishQueryError(s.chatLanguage(), err)
	}
	if len(args) == 2 {
		req.Map, err = s.resolveFishQueryMap(ctx, args[1])
		if err != nil {
			return s.localizeFishQueryError(s.chatLanguage(), err)
		}
	}
	if s.tunableF("fish_weight_cap", 0) > 0 || s.tunableF("hook_entry_cap", 0) > 0 {
		st := s.stateFor(req.UID)
		st.mu.Lock()
		req.Gear = st.GearGuid
		st.mu.Unlock()
	}
	result, err := s.QueryFish(ctx, req)
	if err != nil {
		if errors.Is(err, errFishQueryRegionMapUnsupported) {
			return s.localizeFishQueryError(s.chatLanguage(), err)
		}
		if errors.Is(err, errFishQueryWaterInvalid) {
			s.log.Warn("查鱼水陆数据无效", "err", err)
			return s.localizeFishQueryError(s.chatLanguage(), errFishQueryWaterInvalid)
		}
		s.log.Warn("查鱼失败", "uid", req.UID, "err", err)
		if ctx.Err() != nil {
			return copy.timeout
		}
		if req.Gear == "" && (s.tunableF("fish_weight_cap", 0) > 0 || s.tunableF("hook_entry_cap", 0) > 0) {
			return copy.gearCap
		}
		return copy.unavailable
	}
	language := s.chatLanguage()
	for i := range result.Plans {
		result.Plans[i] = s.localizeFishQueryPlan(language, result.Plans[i])
	}
	return formatFishQueryReplyLang(language, s.speciesChatName(ctx, req.Fish), result)
}

func formatFishQueryReply(fishName string, result *FishQueryResponse) string {
	return formatFishQueryReplyLang("zh", fishName, result)
}

func formatFishQueryRegion(r FishQueryRegion) string {
	return formatFishQueryRegionLang("zh", r)
}

func fishQueryMethodLabel(plan FishQueryPlan) string {
	return fishQueryMethodLabelLang("zh", plan)
}

func (s *Server) receiveFishQuery(ctx *Ctx, text string) ([]byte, bool) {
	if !ctx.ExpectResponse {
		return nil, true
	}
	queryCtx, cancel := context.WithTimeout(ctx.Sess.pushCtx(), fishQueryBudget)
	defer cancel()
	text = strings.TrimSpace(text)
	reply := fishQueryCopyFor(s.chatLanguage()).help
	if len([]rune(text)) <= 100 {
		reply = s.fishQueryReply(queryCtx, ctx.Sess, text)
	}
	c := ctx.Sess.pushCtx()
	tx, err := beginEconomyTx(c, s.DB)
	if err != nil {
		ctx.ReplyFailure("System.IO.IOException", fishQueryCopyFor(s.chatLanguage()).saveFailed)
		return nil, true
	}
	defer func() { _ = tx.Rollback() }()
	id, err := insertContactReply(c, tx, ctx.Sess.Userid, fishQueryContactUID, reply)
	if err == nil {
		err = tx.Commit()
	}
	if err != nil {
		ctx.ReplyFailure("System.IO.IOException", fishQueryCopyFor(s.chatLanguage()).saveFailed)
		return nil, true
	}
	ctx.AfterResponse(func() { s.notifyMail(ctx.Sess.pushCtx(), ctx.Sess.Userid, id) })
	return []byte{0}, true
}
