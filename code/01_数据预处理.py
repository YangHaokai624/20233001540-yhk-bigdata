"""
============================================================
01_数据预处理 — 电力用户数据清洗、转换与导入准备
============================================================
输入：用户基本信息表.txt / 用户日电量明细表.txt / 行业户均月电量.txt
输出：清洗后的CSV文件，供Hive/MySQL/MongoDB加载
============================================================
"""
import pandas as pd
import os

DATA_DIR = r'C:\Users\89286\Desktop\数据仓库'
OUT_DIR = os.path.dirname(os.path.abspath(__file__))

# 1. 加载原始数据 -------------------------------------------
print('加载原始数据...')
user_info = pd.read_csv(f'{DATA_DIR}/用户基本信息表.txt', encoding='utf-8')
daily_elec = pd.read_csv(f'{DATA_DIR}/用户日电量明细表.txt', encoding='utf-8')
trade_monthly = pd.read_csv(f'{DATA_DIR}/行业户均月电量.txt', encoding='utf-8')

print(f'用户信息: {len(user_info):,} 条, {user_info.shape[1]} 列')
print(f'日电量:   {len(daily_elec):,} 条, {daily_elec.shape[1]} 列')
print(f'行业月均: {len(trade_monthly):,} 条, {trade_monthly.shape[1]} 列')

# 2. 数据清洗 -----------------------------------------------
# 2.1 日期格式统一
user_info['build_date'] = pd.to_datetime(user_info['build_date'])
daily_elec['sum_date'] = pd.to_datetime(daily_elec['sum_date'])

# 2.2 检查缺失值
print(f'\n用户信息缺失:\n{user_info.isnull().sum()[user_info.isnull().sum() > 0]}')
print(f'\n日电量缺失:\n{daily_elec.isnull().sum()[daily_elec.isnull().sum() > 0]}')

# 2.3 数据类型修正
daily_elec['d_kwh_quantity'] = pd.to_numeric(daily_elec['d_kwh_quantity'], errors='coerce')
daily_elec['d_kwh_j'] = pd.to_numeric(daily_elec['d_kwh_j'], errors='coerce')
daily_elec['d_kwh_f'] = pd.to_numeric(daily_elec['d_kwh_f'], errors='coerce')
daily_elec['d_kwh_p'] = pd.to_numeric(daily_elec['d_kwh_p'], errors='coerce')
daily_elec['d_kwh_g'] = pd.to_numeric(daily_elec['d_kwh_g'], errors='coerce')

# 2.4 提取年月字段
daily_elec['year_month'] = daily_elec['sum_date'].dt.strftime('%Y%m')
trade_monthly['sum_month'] = trade_monthly['sum_month'].astype(str)

# 3. 保存清洗后数据 -----------------------------------------
# Hive加载用（无表头CSV）
user_info.to_csv(f'{OUT_DIR}/user_info_clean.csv', index=False)
daily_elec.to_csv(f'{OUT_DIR}/daily_elec_clean.csv', index=False)
trade_monthly.to_csv(f'{OUT_DIR}/trade_monthly_clean.csv', index=False)

# MySQL加载用（有表头CSV）
user_info.to_csv(f'{OUT_DIR}/mysql_user_info.csv', index=False)
daily_elec.to_csv(f'{OUT_DIR}/mysql_daily_elec.csv', index=False)

# MongoDB加载用（JSON）
user_info_sample = user_info.head(1000)
user_info_sample.to_json(f'{OUT_DIR}/mongodb_users.json', orient='records', force_ascii=False,date_format='iso')

print(f'\n预处理完成，输出文件已保存至: {OUT_DIR}')
print(f'日电量时间范围: {daily_elec["sum_date"].min()} ~ {daily_elec["sum_date"].max()}')
print(f'用户数: {user_info["user_id"].nunique():,}')
print(f'行业数: {user_info["trade_code"].nunique()}')
print(f'区县数: {user_info["county_code"].nunique()}')
