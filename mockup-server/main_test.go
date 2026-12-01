package main

import (
	"encoding/json"
	"net/http/httptest"
	"strconv"
	"testing"
)

// TestConsultaDeProduto cobre o caminho feliz para todo o catálogo e, em
// seguida, a ordem das verificações: sem token válido a resposta é 401
// mesmo para índices inválidos; com token, índices fora da faixa dão 400.
func TestConsultaDeProduto(t *testing.T) {
	api := handler("sessao")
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
