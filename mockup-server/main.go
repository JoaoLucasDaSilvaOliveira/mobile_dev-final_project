// Comando mockup-server simula a API de catálogo da loja e guarda o
// histórico de visitas num arquivo SQLite.
//
// Ele é iniciado como processo filho pelo app presenter, escuta apenas em
// loopback numa porta efêmera e anuncia essa porta na primeira linha do stdout.
// Toda requisição precisa trazer o token de sessão recebido por argumento, de
// modo que nenhum outro processo da máquina consiga consultar o servidor.
package main

import (
	"crypto/subtle"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"os"
	"strconv"
	"time"
)

// Produto é o contrato JSON compartilhado com o presenter (ver server.dart).
// Imagem é o caminho de um asset empacotado no app, não uma URL.
type Produto struct {
	Imagem    string `json:"imagem"`
	Nome      string `json:"nome"`
	Descricao string `json:"descricao"`
}

// produtos é o catálogo fixo da loja. O índice codifica a posição física:
// indice = reparticao*4 + expositor, com expositor na ordem
// frente(0), direita(1), trás(2), esquerda(3) — a mesma do enum Direcao.
// Assim, cada bloco de quatro linhas corresponde a uma repartição
// percorrendo os quatro expositores.
var produtos = [...]Produto{
	{"assets/produtos/backpack.jpg", "Mochila de lona - R$ 100,00", "Dois bolsos frontais e alça de mão."},
	{"assets/produtos/cup.jpg", "Caneca de cerâmica - R$ 15,99", "Esmalte claro e base em tom de grafite."},
	{"assets/produtos/teaset.jpg", "Jogo de chá - R$ 50,00", "Bule de vidro com infusor e duas xícaras."},
	{"assets/produtos/planters.jpg", "Conjunto de vasos - R$ 200,00", "Vasos pequenos com suportes de madeira."},
	{"assets/produtos/backpack.jpg", "Mochila urbana - R$ 129,90", "Compartimento principal para itens do dia a dia."},
	{"assets/produtos/cup.jpg", "Caneca de café - R$ 19,90", "Caneca pequena com alça larga."},
	{"assets/produtos/teaset.jpg", "Kit de chá para dois - R$ 69,90", "Bule compacto acompanhado de duas xícaras."},
	{"assets/produtos/planters.jpg", "Vasos para suculentas - R$ 39,90", "Vasos compactos para plantas pequenas."},
	{"assets/produtos/backpack.jpg", "Mochila para notebook - R$ 159,90", "Divisória interna acolchoada para notebook."},
	{"assets/produtos/cup.jpg", "Caneca para chá - R$ 24,90", "Caneca de cerâmica com capacidade de 350 ml."},
	{"assets/produtos/teaset.jpg", "Bule com infusor - R$ 49,90", "Infusor removível para preparar chá a granel."},
	{"assets/produtos/planters.jpg", "Vaso de mesa - R$ 29,90", "Vaso baixo para mesa ou prateleira."},
	{"assets/produtos/backpack.jpg", "Mochila de viagem - R$ 189,90", "Bolso externo para acessórios de viagem."},
	{"assets/produtos/cup.jpg", "Caneca de café grande - R$ 34,90", "Caneca de cerâmica com capacidade de 500 ml."},
	{"assets/produtos/teaset.jpg", "Conjunto de xícaras de chá - R$ 44,90", "Duas xícaras de vidro com paredes transparentes."},
	{"assets/produtos/planters.jpg", "Kit de vasos com suporte - R$ 89,90", "Vasos decorativos para organizar plantas na bancada."},
}

// handler monta as rotas da API, todas protegidas pelo token de sessão.
// Fica separado de main para poder ser exercitado com httptest.
func handler(token string, db *sql.DB) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /produtos/{indice}", func(w http.ResponseWriter, r *http.Request) {
		i, err := strconv.Atoi(r.PathValue("indice"))
		if err != nil || !noCatalogo(i) {
			erroIndice(w)
			return
		}
		responderJSON(w, http.StatusOK, produtos[i])
	})

	// CRUD do histórico de visitas.
	mux.HandleFunc("GET /visitas", func(w http.ResponseWriter, r *http.Request) {
		visitas, err := listarVisitas(db)
		if err != nil {
			erroInterno(w, err)
			return
		}
		responderJSON(w, http.StatusOK, visitas)
	})
	mux.HandleFunc("POST /visitas", func(w http.ResponseWriter, r *http.Request) {
		var corpo struct {
			Indice *int `json:"indice"`
		}
		if !lerJSON(w, r, &corpo) || corpo.Indice == nil || !noCatalogo(*corpo.Indice) {
			erroIndice(w)
			return
		}
		v, err := criarVisita(db, *corpo.Indice)
		if err != nil {
			erroInterno(w, err)
			return
		}
		responderJSON(w, http.StatusCreated, v)
	})
	mux.HandleFunc("PATCH /visitas/{id}", func(w http.ResponseWriter, r *http.Request) {
		var corpo struct {
			Favorita *bool `json:"favorita"`
		}
		id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
		if err != nil || !lerJSON(w, r, &corpo) || corpo.Favorita == nil {
			http.Error(w, `Esperado {"favorita": true|false}`, http.StatusBadRequest)
			return
		}
		v, err := favoritarVisita(db, id, *corpo.Favorita)
		if errors.Is(err, sql.ErrNoRows) {
			http.NotFound(w, r)
			return
		}
		if err != nil {
			erroInterno(w, err)
			return
		}
		responderJSON(w, http.StatusOK, v)
	})
	mux.HandleFunc("DELETE /visitas/{id}", func(w http.ResponseWriter, r *http.Request) {
		id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
		if err != nil {
			http.NotFound(w, r)
			return
		}
		existia, err := removerVisita(db, id)
		if err != nil {
			erroInterno(w, err)
			return
		}
		if !existia {
			http.NotFound(w, r)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	})
	mux.HandleFunc("DELETE /visitas", func(w http.ResponseWriter, r *http.Request) {
		if err := limparVisitas(db); err != nil {
			erroInterno(w, err)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	})
	return autenticado(token, mux)
}

// autenticado barra qualquer requisição sem o token antes de chegar às rotas,
// para não revelar nada (nem o tamanho do catálogo) a quem não tem acesso.
// A comparação em tempo constante evita vazar o token pelo tempo de resposta.
func autenticado(token string, next http.Handler) http.Handler {
	esperado := []byte("Bearer " + token)
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if subtle.ConstantTimeCompare([]byte(r.Header.Get("Authorization")), esperado) != 1 {
			w.Header().Set("WWW-Authenticate", "Bearer")
			http.Error(w, "Token inválido", http.StatusUnauthorized)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func noCatalogo(i int) bool { return i >= 0 && i < len(produtos) }

func erroIndice(w http.ResponseWriter) {
	http.Error(w, fmt.Sprintf("Índice esperado de 0 a %d", len(produtos)-1), http.StatusBadRequest)
}

func erroInterno(w http.ResponseWriter, err error) {
	log.Print(err)
	http.Error(w, "Erro interno", http.StatusInternalServerError)
}

// lerJSON decodifica o corpo (limitado a 1 KiB) em destino.
func lerJSON(w http.ResponseWriter, r *http.Request, destino any) bool {
	return json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(destino) == nil
}

func responderJSON(w http.ResponseWriter, status int, valor any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	json.NewEncoder(w).Encode(valor)
}

// main valida os argumentos, abre o banco e a porta e serve até o stdin
// ser fechado.
func main() {
	if len(os.Args) != 3 || os.Args[1] == "" || os.Args[2] == "" {
		log.Fatal("Uso: mockup-server <chave-da-sessao> <arquivo-do-banco>")
	}
	db, err := abrirBanco(os.Args[2])
	if err != nil {
		log.Fatal(err)
	}
	defer db.Close()
	// Porta 0 deixa o SO escolher uma livre; tcp4 + 127.0.0.1 restringe
	// o acesso à própria máquina.
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		log.Fatal(err)
	}
	// ReadHeaderTimeout protege contra clientes lentos (Slowloris).
	server := &http.Server{Handler: handler(os.Args[1], db), ReadHeaderTimeout: 5 * time.Second}
	// Vínculo de ciclo de vida com o processo pai: quando o stdin chega a EOF
	// o servidor se encerra. O pipe fecha mesmo quando o sistema encerra o presenter abruptamente.
	go func() {
		io.Copy(io.Discard, os.Stdin)
		server.Close()
	}()
	// Handshake: a primeira linha do stdout é a porta, lida pelo presenter.
	fmt.Println(listener.Addr().(*net.TCPAddr).Port)
	if err := server.Serve(listener); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Print(err)
	}
}
