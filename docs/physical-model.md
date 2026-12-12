# Физическая модель базы данных (PostgreSQL)

Ниже приведена полная спецификация таблиц, типов данных и ограничений целостности, реализованных в `scripts/initial.sql`.

## 1. `race_end_status` (Справочник статусов финиша)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `status_id` | `INT` | `PRIMARY KEY` | Уникальный идентификатор статуса |
| `status` | `TEXT` | `NOT NULL`, `UNIQUE` | Текстовое описание статуса (`Finished`, `+1 Lap`, `Engine` и др.) |

## 2. `circuits` (Справочник трасс)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `circuit_id` | `INT` | `PRIMARY KEY` | Уникальный идентификатор трассы |
| `circuit_ref` | `TEXT` | `NOT NULL`, `UNIQUE` | Системный текстовый идентификатор трассы |
| `circuit_name` | `TEXT` | `NOT NULL`, `UNIQUE` | Официальное название автодрома |
| `location` | `TEXT` | `NOT NULL` | Город / регион расположения |
| `country` | `TEXT` | `NOT NULL` | Страна проведения этапа |

## 3. `drivers` (Справочник пилотов)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `driver_id` | `INT` | `PRIMARY KEY` | Уникальный идентификатор пилота |
| `driver_ref` | `TEXT` | `NOT NULL`, `UNIQUE` | Системный идентификатор пилота |
| `driver_num` | `INT` | `CHECK (driver_num > 0)` | Постоянный гоночный номер пилота |
| `code` | `VARCHAR(3)` | — | Трёхбуквенный телеметрический код (`VER`, `HAM`, `LEC`) |
| `forename` | `TEXT` | `NOT NULL` | Имя пилота |
| `surname` | `TEXT` | `NOT NULL` | Фамилия пилота |
| `birth_date` | `DATE` | `NOT NULL` | Дата рождения |
| `nationality` | `TEXT` | `NOT NULL` | Гражданство |

## 4. `constructors` (Справочник команд с иерархией преемственности)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `constructor_id` | `INT` | `PRIMARY KEY` | Уникальный идентификатор команды |
| `predecessor_id` | `INT` | `FK -> constructors(constructor_id)`, `CHECK (predecessor_id <> constructor_id)` | Ссылка на команду-предшественника для рекурсивного анализа |
| `constructor_ref` | `TEXT` | `NOT NULL`, `UNIQUE` | Системный идентификатор конструктора |
| `constructor_name` | `TEXT` | `NOT NULL`, `UNIQUE` | Официальное название команды |
| `nationality` | `TEXT` | `NOT NULL` | Страна лицензии конструктора |

## 5. `races` (Календарь этапов Гран-при, 2018–2026)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `race_id` | `INT` | `PRIMARY KEY` | Уникальный идентификатор гонки |
| `season_year` | `INT` | `NOT NULL`, `UNIQUE(season_year, round_num)` | Год чемпионата |
| `round_num` | `INT` | `NOT NULL`, `CHECK (round_num > 0)`, `UNIQUE(season_year, round_num)` | Порядковый номер этапа в сезоне |
| `circuit_id` | `INT` | `NOT NULL`, `FK -> circuits(circuit_id)` | Ссылка на трассу проведения |
| `race_name` | `TEXT` | `NOT NULL` | Официальное название Гран-при |
| `race_date` | `DATE` | `NOT NULL` | Дата проведения гонки |

## 6. `driver_team_history` (История контрактов пилотов — SCD Type 2)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `history_id` | `SERIAL` | `PRIMARY KEY` | Суррогатный ключ периода (допускает возврат пилота в команду) |
| `driver_id` | `INT` | `NOT NULL`, `FK -> drivers(driver_id)` | Ссылка на пилота |
| `constructor_id` | `INT` | `NOT NULL`, `FK -> constructors(constructor_id)` | Ссылка на команду |
| `valid_from` | `DATE` | `NOT NULL` | Дата начала выступлений за команду |
| `valid_to` | `DATE` | `CHECK (valid_to >= valid_from)` | Дата окончания контракта (`NULL` для действующего) |
| `is_current` | `BOOLEAN` | `NOT NULL`, `DEFAULT TRUE` | Флаг актуального состава |

## 7. `results` (Таблица фактов — результаты гонок)
| Атрибут | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `result_id` | `INT` | `PRIMARY KEY` | Уникальный идентификатор результата |
| `race_id` | `INT` | `NOT NULL`, `FK -> races(race_id)` | Ссылка на этап Гран-при |
| `driver_id` | `INT` | `NOT NULL`, `FK -> drivers(driver_id)` | Ссылка на пилота |
| `constructor_id` | `INT` | `NOT NULL`, `FK -> constructors(constructor_id)` | Ссылка на команду |
| `car_num` | `INT` | `CHECK (car_num > 0)` | Номер болида на этапе |
| `grid` | `INT` | `NOT NULL`, `CHECK (grid >= 0)` | Стартовая позиция (`0` — старт с пит-лейн) |
| `position` | `INT` | `CHECK (position > 0)` | Итоговая классификационная позиция (`NULL` при сходе/дисквалификации) |
| `points` | `NUMERIC(4,1)` | `NOT NULL`, `CHECK (points >= 0)`, `DEFAULT 0` | Набранные очки (поддержка половинных очков) |
| `finish_time` | `TEXT` | — | Финишное время победителя или отставание |
| `laps` | `INT` | `NOT NULL`, `CHECK (laps >= 0)` | Количество пройденных кругов |
| `milliseconds` | `INT` | `CHECK (milliseconds > 0)` | Общее время в миллисекундах |
| `status_id` | `INT` | `NOT NULL`, `FK -> race_end_status(status_id)` | Ссылка на статус завершения гонки |