"""
============================================================
04_MongoDB用户画像 — 文档数据库存储与查询
============================================================
说明：MongoDB用于存储用户画像JSON文档（灵活Schema），
      支持按行业、区县、电压等级等多维度快速检索。
      —— 三层数据库架构的NoSQL文档层
注意：需安装 pymongo 库 (pip install pymongo)
      需本地运行 MongoDB 服务 (mongod)
============================================================
"""
import pandas as pd
import json
from datetime import datetime

# -------------------------------------------
# 1. 构建用户画像文档
# -------------------------------------------
print('构建用户画像文档...')
user_info = pd.read_csv(r'C:\Users\89286\Desktop\数据仓库\用户基本信息表.txt', encoding='utf-8')
daily_elec = pd.read_csv(r'C:\Users\89286\Desktop\数据仓库\用户日电量明细表.txt', encoding='utf-8')

# 计算每个用户的用电统计
daily_elec['d_kwh_quantity'] = pd.to_numeric(daily_elec['d_kwh_quantity'], errors='coerce')
user_stats = daily_elec.groupby('user_id').agg(
    total_kwh=('d_kwh_quantity', 'sum'),
    avg_daily_kwh=('d_kwh_quantity', 'mean'),
    max_daily_kwh=('d_kwh_quantity', 'max'),
    days_count=('d_kwh_quantity', 'count')
).reset_index()

# 合并用户基本信息
profiles = user_info.merge(user_stats, on='user_id', how='left')

# 构建JSON文档数组
documents = []
for _, row in profiles.iterrows():
    doc = {
        'user_id': str(row['user_id']),
        'county_code': str(row['county_code']),
        'volt_name': row['volt_name'],
        'elec_type_name': row['elec_type_name'],
        'trade_code': str(row['trade_code']),
        'trade_name': row['trade_name'],
        'contract_cap': float(row['contract_cap']) if pd.notna(row['contract_cap']) else 0,
        'run_cap': float(row['run_cap']) if pd.notna(row['run_cap']) else 0,
        'build_date': row['build_date'] if pd.notna(row['build_date']) else '',
        'usage_stats': {
            'total_kwh': round(float(row['total_kwh']), 2) if pd.notna(row['total_kwh']) else 0,
            'avg_daily_kwh': round(float(row['avg_daily_kwh']), 2) if pd.notna(row['avg_daily_kwh']) else 0,
            'max_daily_kwh': round(float(row['max_daily_kwh']), 2) if pd.notna(row['max_daily_kwh']) else 0,
            'days_count': int(row['days_count']) if pd.notna(row['days_count']) else 0
        },
        'tags': [],
        'profile_date': datetime.now().strftime('%Y-%m-%d')
    }
    # 自动打标签
    if doc['usage_stats']['avg_daily_kwh'] > 50:
        doc['tags'].append('高用电用户')
    if doc['contract_cap'] >= 200:
        doc['tags'].append('大容量用户')
    if doc['volt_name'] == '交流10kV':
        doc['tags'].append('高压用户')
    documents.append(doc)

print(f'生成 {len(documents)} 个用户画像文档')

# -------------------------------------------
# 2. MongoDB 操作示例
# -------------------------------------------

from pymongo import MongoClient

# 连接MongoDB
client = MongoClient('mongodb://localhost:27017/')
db = client['elec_user_profile']
collection = db['user_profiles']

# 批量插入用户画像
collection.insert_many(documents)

# 查询示例1: 查找高用电用户
high_users = collection.find(
    {'usage_stats.avg_daily_kwh': {'$gt': 50}},
    {'user_id': 1, 'trade_name': 1, 'usage_stats': 1}
).limit(10)

# 查询示例2: 按行业聚合统计
pipeline = [
    {'$group': {
        '_id': '$trade_name',
        '用户数': {'$sum': 1},
        '平均日用电': {'$avg': '$usage_stats.avg_daily_kwh'},
        '总用电量': {'$sum': '$usage_stats.total_kwh'}
    }},
    {'$sort': {'总用电量': -1}},
    {'$limit': 10}
]
trade_stats = list(collection.aggregate(pipeline))

# 查询示例3: 按标签查询
tagged = collection.find(
    {'tags': {'$all': ['高压用户', '高用电用户']}},
    {'user_id': 1, 'trade_name': 1, 'tags': 1}
).limit(10)

print('=== 行业聚合结果 ===')
for r in trade_stats:
    print(f'{r["_id"]}: {r["用户数"]}户, 均日{r["平均日用电"]:.1f}kWh')


