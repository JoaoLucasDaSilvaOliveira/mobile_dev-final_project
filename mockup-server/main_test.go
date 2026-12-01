package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"testing"
)

// novaAPI cria o handler com um banco em memória, isolado por teste.
func novaAPI(t *testing.T) http.Handler {
	t.Helper()
	db, err := abrirBanco(":memory:")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Close() })
	return handler("sessao", db)
}

// chamar faz uma requisição autenticada e devolve a resposta gravada.
func chamar(api http.Handler, metodo, caminho, corpo string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(metodo, caminho, strings.NewReader(corpo))
	req.Header.Set("Authorization", "Bearer sessao")
	res := httptest.NewRecorder()
	api.ServeHTTP(res, req)
	return res
}

// TestConsultaDeProduto cobre o caminho feliz para todo o catálogo e, em
// seguida, a ordem das verificações: sem token válido a resposta é 401
// mesmo para índices inválidos; com token, índices fora da faixa dão 400.
func TestConsultaDeProduto(t *testing.T) {
	api := novaAPI(t)
	for i, esperado := range produtos {
		req := httptest.NewRequest("GET", "/produtos/"+strconv.Itoa(i), nil)
		req.Header.Set("Authorization", "Bearer sessao")
		res := httptest.NewRecorder()
		api.ServeHTTP(res, req)
		var recebido Produto
		if err := json.Unmarshal(res.Body.Bytes(), &recebido); err != nil || res.Code != 200 || recebido != esperado {
			t.Fatalf("índice %d: %d %s", i, res.Code, res.Body.String())
		}
	}
	// Casos de erro: token ausente/errado e índice fora da faixa ou não numérico.
	for _, caso := range []struct {
		indice, token string
		status        int
	}{
		{"0", "", 401}, {"0", "Bearer outra", 401}, {strconv.Itoa(len(produtos)), "", 401},
		{strconv.Itoa(len(produtos)), "Bearer sessao", 400}, {"-1", "Bearer sessao", 400}, {"x", "Bearer sessao", 400},
	} {
		req := httptest.NewRequest("GET", "/produtos/"+caso.indice, nil)
		req.Header.Set("Authorization", caso.token)
		res := httptest.NewRecorder()
		api.ServeHTTP(res, req)
		if res.Code != caso.status {
			t.Errorf("índice %s: esperado %d, recebido %d", caso.indice, caso.status, res.Code)
		}
	}
}

// TestHistorico percorre o CRUD: cria duas visitas, lista, favorita, remove
// uma e limpa o resto, conferindo os códigos de erro pelo caminho.
func TestHistorico(t *testing.T) {
	api := novaAPI(t)
	listar := func() []Visita {
		t.Helper()
		var visitas []Visita
		res := chamar(api, "GET", "/visitas", "")
		if err := json.Unmarshal(res.Body.Bytes(), &visitas); err != nil || res.Code != 200 {
			t.Fatalf("listar: %d %s", res.Code, res.Body.String())
		}
		return visitas
	}
	if v := listar(); len(v) != 0 {
		t.Fatalf("histórico deveria começar vazio: %v", v)
	}

	for _, indice := range []string{"3", "5"} {
		if res := chamar(api, "POST", "/visitas", `{"indice":`+indice+`}`); res.Code != 201 {
			t.Fatalf("criar %s: %d %s", indice, res.Code, res.Body.String())
		}
	}
	for _, corpo := range []string{`{"indice":16}`, `{"indice":-1}`, `{}`, `x`} {
		if res := chamar(api, "POST", "/visitas", corpo); res.Code != 400 {
			t.Errorf("criar %s: esperado 400, recebido %d", corpo, res.Code)
		}
	}
	visitas := listar()
	if len(visitas) != 2 || visitas[0].Indice != 5 || visitas[0].Produto != produtos[5] {
		t.Fatalf("esperada a visita 5 primeiro: %+v", visitas)
	}

	recente, antiga := strconv.FormatInt(visitas[0].ID, 10), strconv.FormatInt(visitas[1].ID, 10)
	if res := chamar(api, "PATCH", "/visitas/"+antiga, `{"favorita":true}`); res.Code != 200 {
		t.Fatalf("favoritar: %d %s", res.Code, res.Body.String())
	}
	if v := listar(); v[0].Favorita || !v[1].Favorita {
		t.Errorf("só a visita antiga deveria ser favorita: %+v", v)
	}
	if res := chamar(api, "PATCH", "/visitas/999", `{"favorita":true}`); res.Code != 404 {
		t.Errorf("favoritar inexistente: esperado 404, recebido %d", res.Code)
	}
	if res := chamar(api, "PATCH", "/visitas/"+antiga, `{}`); res.Code != 400 {
		t.Errorf("favoritar sem corpo: esperado 400, recebido %d", res.Code)
	}

	if res := chamar(api, "DELETE", "/visitas/"+recente, ""); res.Code != 204 {
		t.Fatalf("remover: %d", res.Code)
	}
	if res := chamar(api, "DELETE", "/visitas/"+recente, ""); res.Code != 404 {
		t.Errorf("remover de novo: esperado 404, recebido %d", res.Code)
	}
	if v := listar(); len(v) != 1 || v[0].Indice != 3 {
		t.Fatalf("deveria restar a visita 3: %+v", v)
	}

	if res := chamar(api, "DELETE", "/visitas", ""); res.Code != 204 {
		t.Fatalf("limpar: %d", res.Code)
	}
	if v := listar(); len(v) != 0 {
		t.Fatalf("histórico deveria estar vazio: %+v", v)
	}
}

// TestPersistencia garante que o histórico sobrevive ao reabrir o arquivo.
func TestPersistencia(t *testing.T) {
	caminho := t.TempDir() + "/historico.db"
	db, err := abrirBanco(caminho)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := criarVisita(db, 7); err != nil {
		t.Fatal(err)
	}
	db.Close()
	if db, err = abrirBanco(caminho); err != nil {
		t.Fatal(err)
	}
	defer db.Close()
	if v, err := listarVisitas(db); err != nil || len(v) != 1 || v[0].Indice != 7 {
		t.Fatalf("visita não persistiu: %+v %v", v, err)
	}
}
