package admin

import (
	"net/http"

	"rf4server/internal/i18n"
)

// handleEntityNames 按页面语言返回鱼名与物品名。
// 规则仍用 name_zh 落库，这里只给界面显示。
func (s *Server) handleEntityNames(w http.ResponseWriter, r *http.Request) {
	lang, _ := langFromRequest(r)
	writeJSON(w, map[string]any{
		"lang":     lang,
		"fish":     i18n.FishNames(lang),
		"items":    i18n.ItemNames(lang),
		"baits":    i18n.BaitNames(lang),
		"fish_zh":  i18n.FishNames("zh"),
		"items_zh": i18n.ItemNames("zh"),
	})
}
