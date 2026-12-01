package main

import (
	"database/sql"

	_ "github.com/mattn/go-sqlite3"
)

// Visita é um registro persistido do histórico. Só o Indice é gravado no
// banco; o Produto é preenchido a partir do catálogo fixo ao ler.
type Visita struct {
	ID       int64   `json:"id"`
	Indice   int     `json:"indice"`
	Favorita bool    `json:"favorita"`
	Produto  Produto `json:"produto"`
}

// abrirBanco abre (ou cria) o arquivo SQLite e garante a tabela de visitas.
func abrirBanco(caminho string) (*sql.DB, error) {
	db, err := sql.Open("sqlite3", caminho)
	if err != nil {
		return nil, err
	}
	// Uma única conexão serializa as escritas (o SQLite só tem um escritor) e
	// faz o banco ":memory:" dos testes ser sempre o mesmo.
	db.SetMaxOpenConns(1)
	_, err = db.Exec(`CREATE TABLE IF NOT EXISTS visitas (
		id       INTEGER PRIMARY KEY AUTOINCREMENT,
		indice   INTEGER NOT NULL,
		favorita INTEGER NOT NULL DEFAULT 0
	)`)
	if err != nil {
		db.Close()
		return nil, err
	}
	return db, nil
}

// listarVisitas devolve o histórico da mais recente para a mais antiga.
func listarVisitas(db *sql.DB) ([]Visita, error) {
	rows, err := db.Query(`SELECT id, indice, favorita FROM visitas ORDER BY id DESC`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	visitas := []Visita{} // Não nulo, para o JSON vazio ser [] e não null.
	for rows.Next() {
		var v Visita
		if err := rows.Scan(&v.ID, &v.Indice, &v.Favorita); err != nil {
			return nil, err
		}
		v.Produto = produtos[v.Indice]
		visitas = append(visitas, v)
	}
	return visitas, rows.Err()
}

// criarVisita registra a visita a um índice já validado do catálogo.
func criarVisita(db *sql.DB, indice int) (Visita, error) {
	res, err := db.Exec(`INSERT INTO visitas (indice) VALUES (?)`, indice)
	if err != nil {
		return Visita{}, err
	}
	id, err := res.LastInsertId()
	return Visita{ID: id, Indice: indice, Produto: produtos[indice]}, err
}

// favoritarVisita marca ou desmarca a visita. Retorna sql.ErrNoRows se o id
// não existir.
func favoritarVisita(db *sql.DB, id int64, favorita bool) (Visita, error) {
	v := Visita{ID: id, Favorita: favorita}
	err := db.QueryRow(`UPDATE visitas SET favorita = ? WHERE id = ? RETURNING indice`, favorita, id).Scan(&v.Indice)
	if err != nil {
		return Visita{}, err
	}
	v.Produto = produtos[v.Indice]
	return v, nil
}

// removerVisita apaga uma visita e informa se ela existia.
func removerVisita(db *sql.DB, id int64) (bool, error) {
	res, err := db.Exec(`DELETE FROM visitas WHERE id = ?`, id)
	if err != nil {
		return false, err
	}
	n, err := res.RowsAffected()
	return n > 0, err
}

// limparVisitas apaga todo o histórico.
func limparVisitas(db *sql.DB) error {
	_, err := db.Exec(`DELETE FROM visitas`)
	return err
}
