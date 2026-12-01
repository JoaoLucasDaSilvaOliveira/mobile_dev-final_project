package main

import (
	"crypto/subtle"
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

type Produto struct {
	Imagem    string `json:"imagem"`
	Nome      string `json:"nome"`
	Descricao string `json:"descricao"`
}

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

func handler(token string) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /produtos/{indice}", func(w http.ResponseWriter, r *http.Request) {
		if subtle.ConstantTimeCompare([]byte(r.Header.Get("Authorization")), []byte("Bearer "+token)) != 1 {
			w.Header().Set("WWW-Authenticate", "Bearer")
			http.Error(w, "Token inválido", http.StatusUnauthorized)
			return
		}
		i, err := strconv.Atoi(r.PathValue("indice"))
		if err != nil || i < 0 || i >= len(produtos) {
			http.Error(w, fmt.Sprintf("Índice esperado de 0 a %d", len(produtos)), http.StatusBadRequest)
			return
		}
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		json.NewEncoder(w).Encode(produtos[i])
	})
	return mux
}

func main() {
	if len(os.Args) != 2 || os.Args[1] == "" {
		log.Fatal("Informe a chave da sessão como argumento")
	}
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		log.Fatal(err)
	}
	server := &http.Server{Handler: handler(os.Args[1]), ReadHeaderTimeout: 5 * time.Second}
	// O pipe fecha mesmo quando o sistema encerra o presenter abruptamente.
	go func() {
		io.Copy(io.Discard, os.Stdin)
		server.Close()
	}()
	fmt.Println(listener.Addr().(*net.TCPAddr).Port)
	if err := server.Serve(listener); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Fatal(err)
	}
}
