-- ============================================================
-- 03_MySQL元数据设计 — 结构化索引表与维度数据管理
-- ============================================================
-- 说明：MySQL用于存储结构化元数据（行业分类、区县字典、用户档案），
--       与Hive数据仓库形成互补。—— 三层数据库架构的关系型层
-- 数据库：MySQL 8.0
-- ============================================================

CREATE DATABASE IF NOT EXISTS elec_metadata
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;
USE elec_metadata;

-- 1. 行业分类字典表 -----------------------------------------
DROP TABLE IF EXISTS trade_dict;
CREATE TABLE trade_dict (
    trade_code    VARCHAR(10)  PRIMARY KEY COMMENT '行业编码',
    trade_name    VARCHAR(100) NOT NULL    COMMENT '行业名称',
    category      VARCHAR(20)             COMMENT '大类(工业/商业/农业/居民)',
    create_time   DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB COMMENT='行业分类字典';

-- 从Hive dim_trade同步数据
-- INSERT INTO trade_dict (trade_code, trade_name)
-- SELECT DISTINCT trade_code, trade_name FROM hive.dw_elec.dim_user;

-- 2. 区县字典表 ---------------------------------------------
DROP TABLE IF EXISTS county_dict;
CREATE TABLE county_dict (
    county_code   VARCHAR(10)  PRIMARY KEY COMMENT '区县编码',
    county_name   VARCHAR(50)             COMMENT '区县名称',
    city          VARCHAR(30)             COMMENT '所属城市',
    province      VARCHAR(30)  DEFAULT '河北省' COMMENT '省份',
    create_time   DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB COMMENT='区县字典';

-- 3. 用户档案表（快照） -------------------------------------
DROP TABLE IF EXISTS user_profile;
CREATE TABLE user_profile (
    user_id         VARCHAR(20)  PRIMARY KEY COMMENT '用户编号',
    county_code     VARCHAR(10)            COMMENT '区县编码',
    volt_name       VARCHAR(30)            COMMENT '电压等级',
    elec_type_name  VARCHAR(50)            COMMENT '用电类别',
    trade_code      VARCHAR(10)            COMMENT '行业编码',
    trade_name      VARCHAR(100)           COMMENT '行业名称',
    build_date      DATE                   COMMENT '建档日期',
    contract_cap    DECIMAL(10,2)          COMMENT '合同容量(KVA)',
    run_cap         DECIMAL(10,2)          COMMENT '运行容量(KVA)',
    avg_daily_kwh   DECIMAL(12,4)          COMMENT '日均用电量(kWh)',
    profile_date    DATE                   COMMENT '画像日期',
    CONSTRAINT fk_trade FOREIGN KEY (trade_code) REFERENCES trade_dict(trade_code)
) ENGINE=InnoDB COMMENT='用户档案快照表';

-- 4. 查询示例：行业用户分布统计 -----------------------------
-- SELECT t.category, t.trade_name, COUNT(*) AS user_cnt,
--        ROUND(AVG(u.avg_daily_kwh),2) AS avg_kwh
-- FROM user_profile u
-- JOIN trade_dict t ON u.trade_code = t.trade_code
-- GROUP BY t.category, t.trade_name
-- ORDER BY avg_kwh DESC;

-- 5. 查询示例：高用电行业区县下钻 ----------------------------
-- SELECT c.city, u.county_code, u.trade_name,
--        COUNT(*) AS cnt, ROUND(AVG(u.contract_cap),1) AS avg_cap
-- FROM user_profile u
-- JOIN county_dict c ON u.county_code = c.county_code
-- WHERE u.contract_cap > 100
-- GROUP BY c.city, u.county_code, u.trade_name
-- ORDER BY cnt DESC;
