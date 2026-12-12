from pathlib import Path
import numpy as np
import pandas as pd


def format_sql_value(val) -> str:
    if pd.isna(val):
        return "NULL"
    if isinstance(val, (bool, np.bool_)):
        return "TRUE" if val else "FALSE"
    if isinstance(val, (int, float, np.integer, np.floating)):
        return str(val)
    escaped = str(val).replace("'", "''")
    return f"'{escaped}'"


def df_to_insert_sql(df: pd.DataFrame, table_name: str) -> str:
    columns = ", ".join(df.columns)
    rows_sql = [
        f"    ({', '.join(format_sql_value(val) for val in row)})"
        for row in df.itertuples(index=False, name=None)
    ]
    values_block = ",\n".join(rows_sql)
    return f"INSERT INTO {table_name} ({columns})\nVALUES\n{values_block};\n"


def main() -> None:
    raw_dir = Path("raw_data")
    output_path = Path("scripts/seed_data.sql")

    races = pd.read_csv(raw_dir / "races.csv")
    results = pd.read_csv(raw_dir / "results.csv")
    circuits = pd.read_csv(raw_dir / "circuits.csv")
    drivers = pd.read_csv(raw_dir / "drivers.csv")
    constructors = pd.read_csv(raw_dir / "constructors.csv")
    status = pd.read_csv(raw_dir / "status.csv")

    races_filtered = races[races["year"].between(2018, 2026)][
        ["raceId", "year", "round", "circuitId", "name", "date"]
    ].copy()

    race_ids = races_filtered["raceId"].unique()

    results_filtered = results[results["raceId"].isin(race_ids)][
        [
            "resultId", "raceId", "driverId", "constructorId",
            "number", "grid", "position", "points",
            "time", "laps", "milliseconds", "statusId",
        ]
    ].copy()

    driver_ids = results_filtered["driverId"].unique()
    constructor_ids = results_filtered["constructorId"].unique()

    circuits_filtered = circuits[
        ["circuitId", "circuitRef", "name", "location", "country"]
    ].copy()

    drivers_filtered = drivers[drivers["driverId"].isin(driver_ids)][
        ["driverId", "driverRef", "number", "code", "forename", "surname", "dob", "nationality"]
    ].copy()

    constructors_filtered = constructors[constructors["constructorId"].isin(constructor_ids)][
        ["constructorId", "constructorRef", "name", "nationality"]
    ].copy()

    status_filtered = status[["statusId", "status"]].copy()

    races_filtered = races_filtered.rename(columns={
        "raceId": "race_id",
        "year": "season_year",
        "round": "round_num",
        "circuitId": "circuit_id",
        "name": "race_name",
        "date": "race_date",
    })
    results_filtered = results_filtered.rename(columns={
        "resultId": "result_id",
        "raceId": "race_id",
        "driverId": "driver_id",
        "constructorId": "constructor_id",
        "number": "car_num",
        "time": "finish_time",
        "statusId": "status_id",
    })
    circuits_filtered = circuits_filtered.rename(columns={
        "circuitId": "circuit_id",
        "circuitRef": "circuit_ref",
        "name": "circuit_name",
    })
    drivers_filtered = drivers_filtered.rename(columns={
        "driverId": "driver_id",
        "driverRef": "driver_ref",
        "number": "driver_num",
        "dob": "birth_date",
    })
    constructors_filtered = constructors_filtered.rename(columns={
        "constructorId": "constructor_id",
        "constructorRef": "constructor_ref",
        "name": "constructor_name",
    })
    status_filtered = status_filtered.rename(columns={"statusId": "status_id"})

    # Заполнение отсутствующих метаданных для Ryo Hirakawa (driver_id = 872)
    drivers_filtered.loc[
        drivers_filtered["driver_id"] == 872,
        ["birth_date", "nationality"],
    ] = ["1994-03-07", "Japanese"]

    drivers_filtered["driver_num"] = drivers_filtered["driver_num"].astype("Int64")
    results_filtered[["car_num", "position", "milliseconds"]] = (
        results_filtered[["car_num", "position", "milliseconds"]].astype("Int64")
    )

    tables_to_export = [
        ("race_end_status", status_filtered),
        ("circuits", circuits_filtered),
        ("drivers", drivers_filtered),
        ("constructors", constructors_filtered),
        ("races", races_filtered),
        ("results", results_filtered),
    ]

    with output_path.open("w", encoding="utf-8") as f:
        for table_name, df in tables_to_export:
            f.write(df_to_insert_sql(df, table_name) + "\n")


if __name__ == "__main__":
    main()