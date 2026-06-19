-- ============================================================
-- 实验02: 数据仓库设计与开发 — 基于Hive的电力数据仓库
-- ============================================================
-- 数据集: 用户基本信息表 + 用户日电量明细表 + `行业户均月电量`
-- 平台: Hadoop + Hive
-- 架构: 星型模型 (用户电量分析)
--   事实表: fact_daily_elec (日电量明细)
--   维度表: dim_user (用户), dim_date (日期), dim_trade (`行业`), dim_county (`区县`)
-- ============================================================

-- ============================================================
-- 第一部分: 创建数据库
-- ============================================================
CREATE DATABASE IF NOT EXISTS dw_elec
COMMENT '电力数据仓库';
USE dw_elec;

-- ============================================================
-- 第二部分: 创建维度表
-- ============================================================

-- 1. 用户维度表 (CSV为11列，此处定义全部列，status_name和flag后续查询中忽略)
DROP TABLE IF EXISTS dim_user;
CREATE TABLE dim_user (
    user_id         STRING COMMENT '用户编号',
    county_code     STRING COMMENT '区县编码',
    volt_name       STRING COMMENT '电压等级',
    elec_type_name  STRING COMMENT '用电类别',
    status_name     STRING COMMENT '用户状态(额外列)',
    trade_code      STRING COMMENT '行业编码',
    trade_name      STRING COMMENT '行业名称',
    build_date      STRING COMMENT '建档日期',
    contract_cap    DOUBLE COMMENT '合同容量(KVA)',
    run_cap         DOUBLE COMMENT '运行容量(KVA)',
    flag            STRING COMMENT '标志位(额外列)'
)
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE
TBLPROPERTIES ('skip.header.line.count'='1');

-- 2. 日期维度表 (手工构建常见日期维度)
DROP TABLE IF EXISTS dim_date;
CREATE TABLE dim_date (
    date_id     STRING COMMENT '日期，格式YYYY-MM-DD',
    year        INT    COMMENT '年',
    quarter     INT    COMMENT '季度(1-4)',
    month       INT    COMMENT '月(1-12)',
    day         INT    COMMENT '日(1-31)',
    week_day    INT    COMMENT '星期几(1-7)',
    is_weekend  INT    COMMENT '是否周末(0/1)'
)
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE;

-- 3. 行业维度表
DROP TABLE IF EXISTS dim_trade;
CREATE TABLE dim_trade (
    trade_code  STRING COMMENT '行业编码',
    trade_name  STRING COMMENT '`行业名称`'
)
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE;

-- 4. 区县维度表
DROP TABLE IF EXISTS dim_county;
CREATE TABLE dim_county (
    county_code STRING COMMENT '`区县编码`',
    county_name STRING COMMENT '区县名称(需补充)'
)
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE;

-- ============================================================
-- 第三部分: 创建事实表
-- ============================================================

-- 5. 日电量明细事实表 (分区表，按月份分区)
DROP TABLE IF EXISTS fact_daily_elec;
CREATE TABLE fact_daily_elec (
    user_id        STRING COMMENT '用户编号',
    sum_date       STRING COMMENT '日期',
    d_kwh_quantity DOUBLE COMMENT '`总电量`(kWh)',
    d_kwh_j        DOUBLE COMMENT '尖时段电量',
    d_kwh_f        DOUBLE COMMENT '峰时段电量',
    d_kwh_p        DOUBLE COMMENT '平时段电量',
    d_kwh_g        DOUBLE COMMENT '谷时段电量'
)
PARTITIONED BY (year_month STRING COMMENT '年月分区，格式YYYYMM')
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE
TBLPROPERTIES ('skip.header.line.count'='1');

-- 6. 行业月电量汇总事实表
DROP TABLE IF EXISTS fact_monthly_trade_elec;
CREATE TABLE fact_monthly_trade_elec (
    sum_month       STRING COMMENT '年月',
    trade_code      STRING COMMENT '行业编码',
    county_code     STRING COMMENT '`区县编码`',
    avg_settle_pq   DOUBLE COMMENT '户均月电量'
)
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE
TBLPROPERTIES ('skip.header.line.count'='1');

-- ============================================================
-- 第四部分: 加载数据
-- ============================================================

-- 加载用户维度 (从本地文件)
LOAD DATA LOCAL INPATH 'C:/Users/89286/hive-data/user_info.txt'
OVERWRITE INTO TABLE dim_user;

-- 加载行业月电量事实表
LOAD DATA LOCAL INPATH 'C:/Users/89286/hive-data/trade_elec.txt'
OVERWRITE INTO TABLE fact_monthly_trade_elec;

-- 加载日电量明细 (动态分区)
-- 先设置动态分区模式
SET hive.exec.dynamic.partition = true;
SET hive.exec.dynamic.partition.mode = nonstrict;

-- 从临时表或直接加载
LOAD DATA LOCAL INPATH 'C:/Users/89286/hive-data/daily_elec.txt'
INTO TABLE fact_daily_elec;

-- 或按月份分区加载 (根据实际sum_date解析年月)
-- INSERT OVERWRITE TABLE fact_daily_elec PARTITION (year_month)
-- SELECT user_id, sum_date, d_kwh_quantity, d_kwh_j, d_kwh_f, d_kwh_p, d_kwh_g,
--        SUBSTR(sum_date, 1, 7) AS year_month
-- FROM temp_daily_raw;

-- 生成日期维度 (2020-2021年)
INSERT INTO dim_date
SELECT
    dt,
    YEAR(dt),
    QUARTER(dt),
    MONTH(dt),
    DAY(dt),
    DAYOFWEEK(dt),
    CASE WHEN DAYOFWEEK(dt) IN (1, 7) THEN 1 ELSE 0 END
FROM (
    SELECT DATE_ADD('2020-01-01', pos) AS dt
    FROM (
        SELECT posexplode(split(space(730), '')) AS (pos, val)
    ) t
) dates
WHERE dt <= '2021-12-31';

-- 提取行业维度
INSERT INTO dim_trade
SELECT DISTINCT trade_code, trade_name
FROM dim_user
WHERE trade_code IS NOT NULL;

-- ============================================================
-- 第五部分: OLAP分析查询
-- ============================================================
-- 注意：Hive 4.x 在本地模式下 auto.convert.join 有兼容性问题，需关闭
SET hive.auto.convert.join=false;

-- ---------- 查询1: 各行业日`总电量` Top 10 ----------
SELECT
    u.trade_name     AS `行业名称`,
    SUM(f.d_kwh_quantity) AS `总电量_kWh`,
    COUNT(DISTINCT f.user_id) AS `用户数`
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
GROUP BY u.trade_name
ORDER BY `总电量_kWh` DESC
LIMIT 10;

-- ---------- 查询2: 各区县月均电量 ----------
SELECT
    u.county_code AS `区县编码`,
    SUBSTR(f.sum_date, 1, 7) AS `月份`,
    ROUND(AVG(f.d_kwh_quantity), 2) AS `户均日电量`
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
GROUP BY u.county_code, SUBSTR(f.sum_date, 1, 7)
ORDER BY `月份`, `户均日电量` DESC;

-- ---------- 查询3: 峰谷电量占比分析 ----------
SELECT
    u.trade_name  AS `行业名称`,
    ROUND(SUM(f.d_kwh_f) / SUM(f.d_kwh_quantity) * 100, 2) AS `峰电量占比`,
    ROUND(SUM(f.d_kwh_p) / SUM(f.d_kwh_quantity) * 100, 2) AS `平电量占比`,
    ROUND(SUM(f.d_kwh_g) / SUM(f.d_kwh_quantity) * 100, 2) AS `谷电量占比`
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
GROUP BY u.trade_name
ORDER BY `峰电量占比` DESC;

-- ---------- 查询4: 月度用电量环比增长 ----------
SELECT
    `月份`,
    `月总电量_kWh`,
    LAG(`月总电量_kWh`) OVER (ORDER BY `月份`) AS `上月总电量`,
    ROUND(
        (`月总电量_kWh` - LAG(`月总电量_kWh`) OVER (ORDER BY `月份`))
        / LAG(`月总电量_kWh`) OVER (ORDER BY `月份`) * 100, 2
    ) AS `环比增长率`
FROM (
    SELECT
        SUBSTR(sum_date, 1, 7) AS `月份`,
        SUM(d_kwh_quantity)    AS `月总电量_kWh`
    FROM fact_daily_elec
    GROUP BY SUBSTR(sum_date, 1, 7)
) t
ORDER BY `月份`;

-- ---------- 查询5: 高用电量用户画像 ----------
SELECT
    u.user_id,
    u.trade_name   AS `行业`,
    u.volt_name    AS `电压等级`,
    u.contract_cap AS `合同容量`,
    ROUND(AVG(f.d_kwh_quantity), 2) AS `日均电量_kWh`
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
GROUP BY u.user_id, u.trade_name, u.volt_name, u.contract_cap
HAVING AVG(f.d_kwh_quantity) > 50
ORDER BY `日均电量_kWh` DESC
LIMIT 20;

-- ---------- 查询6: 行业维度下钻 (`行业` → `区县`) ----------
SELECT
    u.trade_name   AS `行业`,
    u.county_code  AS `区县`,
    COUNT(DISTINCT f.user_id) AS `用户数`,
    ROUND(SUM(f.d_kwh_quantity), 2) AS `总电量`
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
WHERE u.trade_name = '城乡居民生活用电'
GROUP BY u.trade_name, u.county_code
ORDER BY `总电量` DESC;

-- ---------- 查询7: CUBE多维聚合 ----------
SELECT
    COALESCE(u.trade_name, 'ALL')  AS `行业`,
    COALESCE(SUBSTR(f.sum_date, 1, 7), 'ALL') AS `月份`,
    ROUND(SUM(f.d_kwh_quantity), 2) AS `总电量`
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
GROUP BY u.trade_name, SUBSTR(f.sum_date, 1, 7)
WITH CUBE
ORDER BY `行业`, `月份`;

-- ---------- 查询8: 行业户均电量与基准对比 ----------
SELECT
    t.trade_name    AS `行业`,
    m.sum_month     AS `月份`,
    ROUND(m.avg_settle_pq, 2) AS `行业户均月电量`,
    ROUND(COALESCE(AVG(daily.`用户总电量`), 0), 2) AS `实际户均月电量`
FROM fact_monthly_trade_elec m
JOIN dim_trade t ON m.trade_code = t.trade_code
LEFT JOIN (
    SELECT
        u.trade_code,
        SUBSTR(f.sum_date, 1, 6) AS ym,
        SUM(f.d_kwh_quantity) AS `用户总电量`
    FROM fact_daily_elec f
    JOIN dim_user u ON f.user_id = u.user_id
    GROUP BY u.trade_code, SUBSTR(f.sum_date, 1, 6)
) daily ON m.trade_code = daily.trade_code AND m.sum_month = daily.ym
GROUP BY t.trade_name, m.sum_month, m.avg_settle_pq
ORDER BY m.sum_month, t.trade_name;

-- ============================================================
-- 第六部分: 视图创建 (常用分析视图)
-- ============================================================

-- 视图1: 用户日电量宽表 (事实+维度)
CREATE VIEW IF NOT EXISTS v_user_daily_elec AS SELECT
    f.user_id,
    f.sum_date,
    f.d_kwh_quantity,
    f.d_kwh_j,
    f.d_kwh_f,
    f.d_kwh_p,
    f.d_kwh_g,
    u.trade_name,
    u.trade_code,
    u.county_code,
    u.volt_name,
    u.elec_type_name,
    u.contract_cap
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id;

-- 视图2: 行业月度汇总
CREATE VIEW IF NOT EXISTS v_trade_monthly_summary AS SELECT
    u.trade_name,
    SUBSTR(f.sum_date, 1, 7) AS month,
    COUNT(DISTINCT f.user_id) AS user_cnt,
    ROUND(SUM(f.d_kwh_quantity), 2) AS total_kwh,
    ROUND(AVG(f.d_kwh_quantity), 2) AS avg_daily_kwh
FROM fact_daily_elec f
JOIN dim_user u ON f.user_id = u.user_id
GROUP BY u.trade_name, SUBSTR(f.sum_date, 1, 7);

-- ============================================================
-- 附注
-- ============================================================
-- 1. 执行前需将数据文件上传至HDFS或本地路径
--    hadoop fs -put 用户基本信息表.txt /home/hadoop/data/
--    hadoop fs -put 用户日电量明细表.txt /home/hadoop/data/
--    hadoop fs -put `行业户均月电量`.txt /home/hadoop/data/
--
-- 2. 若数据量较大，建议将事实表存储格式改为ORC或Parquet:
--    STORED AS ORC
--    TBLPROPERTIES ('orc.compress'='SNAPPY')
--
-- 3. 星型模型架构图:
--                    +-----------+
--                    | dim_date  |
--                    +-----+-----+
--                          |
--    +-----------+  +------+------+  +------------+
--    | dim_user  +--+fact_daily   +--+ dim_trade  |
--    +-----------+  |   _elec     |  +------------+
--                   +------+------+
--                          |
--                   +------+------+
--                   | dim_county  |
--                   +-------------+
