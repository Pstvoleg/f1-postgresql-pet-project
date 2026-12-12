CREATE TABLE IF NOT EXISTS race_end_status(
    status_id INT PRIMARY KEY,
    status TEXT NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS circuits(
    circuit_id INT PRIMARY KEY,
    circuit_ref TEXT NOT NULL UNIQUE,
    circuit_name TEXT NOT NULL UNIQUE,
    location TEXT NOT NULL,
    country TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS drivers(
    driver_id INT PRIMARY KEY,
    driver_ref TEXT NOT NULL UNIQUE,
    driver_num INT CHECK(driver_num > 0),
    code VARCHAR(3),
    forename TEXT NOT NULL,
    surname TEXT NOT NULL,
    birth_date DATE NOT NULL,
    nationality TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS races(
    race_id INT PRIMARY KEY,
    season_year INT NOT NULL,
    round_num INT NOT NULL CHECK(round_num > 0),
    circuit_id INT NOT NULL REFERENCES circuits(circuit_id),
    race_name TEXT NOT NULL,
    race_date DATE NOT NULL,
    UNIQUE(season_year, round_num)
);
CREATE TABLE IF NOT EXISTS constructors(
    constructor_id INT PRIMARY KEY,
    predecessor_id INT REFERENCES constructors(constructor_id) CHECK (predecessor_id <> constructor_id),
    constructor_ref TEXT NOT NULL UNIQUE,
    constructor_name TEXT NOT NULL UNIQUE,
    nationality TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS driver_team_history(
    history_id SERIAL PRIMARY KEY,
    driver_id INT NOT NULL REFERENCES drivers(driver_id),
    constructor_id INT NOT NULL REFERENCES constructors(constructor_id),
    valid_from DATE NOT NULL,
    valid_to DATE CHECK(valid_to >= valid_from),
    is_current BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE TABLE IF NOT EXISTS results(
    result_id INT PRIMARY KEY,
    race_id INT NOT NULL REFERENCES races(race_id),
    driver_id INT NOT NULL REFERENCES drivers(driver_id),
    constructor_id INT NOT NULL REFERENCES constructors(constructor_id),
    car_num INT CHECK(car_num > 0),
    grid INT NOT NULL CHECK(grid >= 0),
    position INT CHECK(position > 0),
    points NUMERIC(4,1) NOT NULL CHECK(points >= 0) DEFAULT 0,
    finish_time TEXT,
    laps INT NOT NULL CHECK(laps >= 0),
    milliseconds INT CHECK(milliseconds > 0),
    status_id INT NOT NULL REFERENCES race_end_status(status_id)
);