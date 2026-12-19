// Nomes de peixe e item para a tela. As regras continuam gravando o nome chinês.
import { LANG, tr } from './i18n.js';
import { api } from './core.js';

let fish = {};
let items = {};
let baits = {};
let fishByZh = {};
let itemsByZh = {};

function invert(map) {
  const out = {};
  for (const [key, name] of Object.entries(map || {})) {
    if (name) out[name] = key;
  }
  return out;
}

export async function loadEntityNames() {
  try {
    const data = await api('/api/entity-names');
    fish = data.fish || {};
    items = data.items || {};
    baits = data.baits || {};
    fishByZh = invert(data.fish_zh);
    itemsByZh = invert(data.items_zh);
  } catch {
    fish = {};
    items = {};
    baits = {};
    fishByZh = {};
    itemsByZh = {};
  }
}

export function fishLabel(key, fallback) {
  if (LANG === 'zh') return fallback || key || '';
  return fish[key] || fallback || key || '';
}

export function itemLabel(id, fallback) {
  if (LANG === 'zh') return fallback || id || '';
  return items[id] || fallback || id || '';
}

export function sourceNameLabel(name) {
  if (!name || LANG === 'zh') return name;
  if (baits[name]) return baits[name];
  const fishKey = fishByZh[name];
  if (fishKey && fish[fishKey]) return fish[fishKey];
  const itemKey = itemsByZh[name];
  if (itemKey && items[itemKey]) return items[itemKey];
  if (LANG === 'pt') {
    const seriesBaits = name.replace(/\s*系列饵$/, '').trim();
    if (seriesBaits !== name.trim()) return 'Iscas da série ' + seriesBaits;
    const series = name.replace(/\s*系列$/, '').trim();
    if (series !== name.trim()) return 'Série ' + series;
  }
  return name;
}

export function baitLabel(name) {
  const labeled = sourceNameLabel(name);
  return labeled !== name ? labeled : tr(name);
}
