package admin

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestEntityNamesPortuguese(t *testing.T) {
	s := &Server{}
	rec := httptest.NewRecorder()
	s.handleEntityNames(rec, httptest.NewRequest(http.MethodGet, "/api/entity-names?lang=pt", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("status %d", rec.Code)
	}
	var body struct {
		Lang  string            `json:"lang"`
		Fish  map[string]string `json:"fish"`
		Items map[string]string `json:"items"`
		Baits map[string]string `json:"baits"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if body.Lang != "pt" {
		t.Fatalf("lang = %q, want pt", body.Lang)
	}
	if body.Fish["c.roach"] != "Pardelha Comum" {
		t.Fatalf("c.roach = %q, want Pardelha Comum", body.Fish["c.roach"])
	}
	if body.Items["worm_01"] != "Minhoca" {
		t.Fatalf("worm_01 = %q, want Minhoca", body.Items["worm_01"])
	}
	if body.Items["papermap_ladoga_01"] != "Mapa de Ladoga" {
		t.Fatalf("papermap_ladoga_01 = %q, want Mapa de Ladoga", body.Items["papermap_ladoga_01"])
	}
	if body.Items["aroma_aniseoil"] != "Óleo De Anis" {
		t.Fatalf("aroma_aniseoil = %q, want Óleo De Anis", body.Items["aroma_aniseoil"])
	}
	if body.Baits["红蚯蚓"] != "Minhoca vermelha" {
		t.Fatalf("红蚯蚓 = %q, want Minhoca vermelha", body.Baits["红蚯蚓"])
	}
}
