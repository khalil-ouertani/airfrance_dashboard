#!/usr/bin/env python3
import argparse
import json
from pathlib import Path
import sys
from typing import List, Tuple

import duckdb
import pandas as pd


def run_sql_file(connector: duckdb.DuckDBPyConnection, path: Path) -> None:
    """Exécute un fichier SQL et log l'opération."""
    if not path.exists():
        raise FileNotFoundError(f"Fichier SQL introuvable: {path}")
    with path.open('r', encoding='utf-8') as f:
        query = f.read()
    connector.execute(query)
    print(f"[OK] Exécuté : {path}")


def denormalize_airports(json_path: Path) -> pd.DataFrame:
    """Dénormalise airport_ref.json et retourne un dataframe."""
    if not json_path.exists():
        raise FileNotFoundError(f"JSON introuvable: {json_path}")
    with json_path.open('r', encoding='utf-8') as f:
        data = json.load(f)

    rows = []
    # Structure : geo_region -> COUNTRY_LIST -> CITY_LIST -> AIRPORT_LIST
    for geo_region in data:
        geo_code = geo_region.get('GEO_CODE')
        for country in geo_region.get('COUNTRY_LIST', []):
            country_name = country.get('COUNTRY_NAME')
            country_code = country.get('COUNTRY_CODE')
            for city in country.get('CITY_LIST', []):
                city_name = city.get('CITY_NAME')
                city_code = city.get('CITY_CODE')
                for airport in city.get('AIRPORT_LIST', []):
                    airport_code = airport.get('AIRPORT_CODE')
                    airport_name = airport.get('AIRPORT_NAME')
                    rows.append({
                        'GEO_CODE': geo_code,
                        'COUNTRY_NAME': country_name,
                        'COUNTRY_CODE': country_code,
                        'CITY_NAME': city_name,
                        'CITY_CODE': city_code,
                        'AIRPORT_CODE': airport_code,
                        'AIRPORT_NAME': airport_name,
                    })
    df = pd.DataFrame(rows)
    return df


def export_views_to_csv(connector: duckdb.DuckDBPyConnection, out_dir: Path) -> None:
    """Exporte toutes les vues KPI sous format CSV."""
    out_dir.mkdir(parents=True, exist_ok=True)
    views: List[Tuple[str, str]] = connector.execute(
        """
        SELECT schema_name, view_name
        FROM duckdb_views
        WHERE NOT internal
          AND NOT temporary
          AND schema_name = 'main'
        """
    ).fetchall()

    if not views:
        print("[INFO] Aucune vue trouvée dans le schéma 'main'.")
        return

    for schema_name, view_name in views:
        print(f"[INFO] Export de la vue : {view_name}")
        df_view = connector.execute(f'SELECT * FROM "{schema_name}"."{view_name}"').fetchdf()
        df_view.to_csv(out_dir / f"{view_name}.csv", index=False, encoding="utf-8-sig")
    print("[OK] Export des vues métier terminé.")



def parse_args() -> argparse.Namespace:
    here = Path(__file__).resolve().parent
    default_data = (here / ".." / "data").resolve()
    default_sql = (here / ".." / "sql").resolve()
    default_outputs = (here / ".." / "outputs").resolve()
    default_db = (default_outputs / "airfrance.duckdb").resolve()

    parser = argparse.ArgumentParser()
    parser.add_argument("--data-dir", type=Path, default=default_data)
    parser.add_argument("--sql-dir", type=Path, default=default_sql)
    parser.add_argument("--outputs-dir", type=Path, default=default_outputs)
    parser.add_argument("--db", type=Path, default=default_db)
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    data_dir: Path = args.data_dir
    sql_dir: Path = args.sql_dir
    outputs_dir: Path = args.outputs_dir
    db_path: Path = args.db

    outputs_dir.mkdir(parents=True, exist_ok=True)

    # Dénormalisation JSON -> CSV
    json_path = data_dir / "airport_ref.json"
    csv_path = data_dir / "airport_ref.csv"
    print(f"[INFO] Dénormalisation de {json_path} -> {csv_path}")
    df_airports = denormalize_airports(json_path)
    df_airports.to_csv(csv_path, index=False, encoding="utf-8")

    # Connexion DuckDB
    connector = duckdb.connect(str(db_path))

    # Exécution des scripts SQL
    try:
        run_sql_file(connector, sql_dir / "01_load_tables.sql")
        run_sql_file(connector, sql_dir / "02_clean_tables.sql")
        run_sql_file(connector, sql_dir / "03_merge_tables.sql")
    except Exception as e:
        print(f"[ERREUR] Échec lors de l'exécution des scripts SQL : {e}")
        return 1

    # Export de la table finale
    final_csv = outputs_dir / "table_finale.csv"
    print(f"[INFO] Export de flights_enriched -> {final_csv}")
    connector.execute(
        f"""
        COPY flights_enriched
        TO '{final_csv.as_posix()}'
        (FORMAT CSV, HEADER, DELIMITER ',');
        """
    )
    print(f"[OK] {final_csv}")

    # KPIs
    try:
        run_sql_file(connector, sql_dir / "04_KPIs.sql")
    except Exception as e:
        print(f"[ERREUR] Échec lors de l'exécution de 04_KPIs.sql : {e}")
        return 1

    # Export des vues KPI
    views_export_dir = outputs_dir / "views"
    export_views_to_csv(connector, views_export_dir)

    connector.close()
    print("[TERMINE] Pipeline exécuté avec succès.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
