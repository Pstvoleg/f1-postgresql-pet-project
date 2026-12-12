-- 1. Составной B-tree для связи результатов с пилотами и этапами
-- Ускоряет JOIN, оконные функции по пилотам и подзапросы EXISTS (Запросы №1, №6, №9–12)
CREATE INDEX IF NOT EXISTS idx_results_driver_race
    ON results (driver_id, race_id);

-- 2. Составной B-tree для командной аналитики и SELF JOIN напарников
-- Ускоряет дуэли внутри команды, рекурсию по конструкторам и двойные финиши (Запросы №7, №13, №15)
CREATE INDEX IF NOT EXISTS idx_results_constructor_race
    ON results (constructor_id, race_id);

-- 3. Составной индекс под SCD Type 2 (поиск контракта по пилоту и дате гонки)
-- Ускоряет нестрогий JOIN по интервалу дат при аудите истории команд (Запрос №14)
CREATE INDEX IF NOT EXISTS idx_dth_driver_dates
    ON driver_team_history (driver_id, valid_from, valid_to);

-- 4. Частичный индекс (Partial Index) только по победам
-- Занимает минимум места и ускоряет подсчёт побед и фильтрацию по position = 1 (Запросы №8, №9, №13)
CREATE INDEX IF NOT EXISTS idx_results_wins_driver
    ON results (driver_id)
    WHERE position = 1;

-- Обновляем статистику таблиц для планировщика запросов
ANALYZE results;
ANALYZE driver_team_history;