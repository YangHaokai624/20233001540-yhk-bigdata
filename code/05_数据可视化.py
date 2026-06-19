"""
============================================================
05_数据可视化 — 电力用户行为分析图表生成
============================================================
生成7张可视化图表，用于课程设计报告展示。
============================================================
"""
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib
import numpy as np

matplotlib.rcParams['font.sans-serif'] = ['SimHei']
matplotlib.rcParams['axes.unicode_minus'] = False

DATA_DIR = r'C:\Users\89286\Desktop\数据仓库'
OUT_DIR = r'C:\Users\89286\Desktop\数据仓库\20233001540杨皓凯\大数据编程课程设计_杨皓凯\images'

# 加载数据
user_info = pd.read_csv(f'{DATA_DIR}/用户基本信息表.txt', encoding='utf-8')
daily_elec = pd.read_csv(f'{DATA_DIR}/用户日电量明细表.txt', encoding='utf-8')

print(f'用户数据: {len(user_info):,} 条')
print(f'电量数据: {len(daily_elec):,} 条')

# 关联用户信息
df = daily_elec.merge(user_info[['user_id','trade_name','county_code','volt_name','contract_cap']],
                       on='user_id', how='left')

# ============================================================
# 图1: 行业用电总量排行 (Top 15)
# ============================================================
industry_total = df.groupby('trade_name')['d_kwh_quantity'].sum().sort_values(ascending=True)
top15 = industry_total.tail(15)

fig, ax = plt.subplots(figsize=(12, 7))
colors = plt.cm.Blues(np.linspace(0.3, 0.9, len(top15)))
ax.barh(range(len(top15)), top15.values, color=colors, edgecolor='white')
ax.set_yticks(range(len(top15)))
ax.set_yticklabels([f'{n[:30]}' for n in top15.index], fontsize=8)
ax.set_xlabel('总用电量 (kWh)', fontsize=12)
ax.set_title('各行业用电总量 Top 15', fontsize=15, fontweight='bold')
for i, v in enumerate(top15.values):
    ax.text(v + 1000, i, f'{v/1e6:.1f}M', va='center', fontsize=7)
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图1_行业用电总量排行.png', dpi=200, bbox_inches='tight')
plt.close()
print('图1 已保存')

# ============================================================
# 图2: 月度用电趋势
# ============================================================
df['month'] = pd.to_datetime(daily_elec['sum_date']).dt.to_period('M')
monthly = df.groupby('month')['d_kwh_quantity'].sum()

fig, ax = plt.subplots(figsize=(12, 5))
months_str = [str(m) for m in monthly.index]
ax.plot(months_str, monthly.values, 'o-', color='#2196F3', linewidth=2, markersize=5)
ax.fill_between(range(len(months_str)), monthly.values, alpha=0.15, color='#2196F3')
ax.set_xlabel('月份', fontsize=12)
ax.set_ylabel('总用电量 (kWh)', fontsize=12)
ax.set_title('月度用电量趋势', fontsize=15, fontweight='bold')
ax.tick_params(axis='x', rotation=45)
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图2_月度用电趋势.png', dpi=200, bbox_inches='tight')
plt.close()
print('图2 已保存')

# ============================================================
# 图3: 峰谷平时段电量占比 (饼图)
# ============================================================
peak = daily_elec['d_kwh_f'].sum()
flat = daily_elec['d_kwh_p'].sum()
valley = daily_elec['d_kwh_g'].sum()
sharp = daily_elec['d_kwh_j'].sum()

fig, ax = plt.subplots(figsize=(8, 8))
sizes = [peak, flat, valley, sharp]
labels = [f'峰时段\n{peak/1e6:.1f}M kWh', f'平时段\n{flat/1e6:.1f}M kWh',
          f'谷时段\n{valley/1e6:.1f}M kWh', f'尖时段\n{sharp/1e6:.1f}M kWh']
colors_pie = ['#e74c3c', '#f39c12', '#2ecc71', '#3498db']
explode = (0.03, 0.03, 0.03, 0.03)
wedges, texts, autotexts = ax.pie(sizes, explode=explode, labels=labels,
                                   colors=colors_pie, autopct='%1.1f%%',
                                   startangle=140, pctdistance=0.6)
for t in autotexts:
    t.set_fontsize(10)
    t.set_fontweight('bold')
ax.set_title('峰谷平尖时段电量占比', fontsize=15, fontweight='bold')
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图3_峰谷电量占比饼图.png', dpi=200, bbox_inches='tight')
plt.close()
print('图3 已保存')

# ============================================================
# 图4: 电压等级分布 (柱状图)
# ============================================================
volt_counts = user_info['volt_name'].value_counts()

fig, ax = plt.subplots(figsize=(10, 6))
colors_bar = ['#3498db', '#2ecc71', '#e74c3c', '#f39c12', '#9b59b6']
ax.bar(range(len(volt_counts)), volt_counts.values, color=colors_bar[:len(volt_counts)],
       edgecolor='white', linewidth=1)
ax.set_xticks(range(len(volt_counts)))
ax.set_xticklabels(volt_counts.index, fontsize=11)
ax.set_ylabel('用户数量', fontsize=12)
ax.set_title('用户电压等级分布', fontsize=15, fontweight='bold')
for i, v in enumerate(volt_counts.values):
    ax.text(i, v + 50, f'{v:,}', ha='center', fontsize=10)
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图4_电压等级分布.png', dpi=200, bbox_inches='tight')
plt.close()
print('图4 已保存')

# ============================================================
# 图5: 用户日用电量分布 (直方图)
# ============================================================
user_avg = df.groupby('user_id')['d_kwh_quantity'].mean()

fig, ax = plt.subplots(figsize=(10, 6))
ax.hist(user_avg.clip(upper=user_avg.quantile(0.99)), bins=60,
        color='steelblue', edgecolor='white', alpha=0.85)
ax.axvline(x=user_avg.median(), color='#e74c3c', linestyle='--', linewidth=2,
           label=f'中位数 = {user_avg.median():.1f} kWh')
ax.axvline(x=user_avg.mean(), color='#2ecc71', linestyle='--', linewidth=2,
           label=f'均值 = {user_avg.mean():.1f} kWh')
ax.set_xlabel('日均用电量 (kWh)', fontsize=12)
ax.set_ylabel('用户数量', fontsize=12)
ax.set_title('用户日均用电量分布', fontsize=15, fontweight='bold')
ax.legend(fontsize=10)
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图5_用户日均用电量分布.png', dpi=200, bbox_inches='tight')
plt.close()
print('图5 已保存')

# ============================================================
# 图6: 行业×电压等级 热力图
# ============================================================
top_trades = df['trade_name'].value_counts().head(8).index
df_heat = df[df['trade_name'].isin(top_trades)]
cross = pd.crosstab(df_heat['trade_name'], df_heat['volt_name'])

fig, ax = plt.subplots(figsize=(12, 7))
im = ax.imshow(cross.values, cmap='YlOrRd', aspect='auto')
ax.set_xticks(range(len(cross.columns)))
ax.set_xticklabels(cross.columns, fontsize=10)
ax.set_yticks(range(len(cross.index)))
ax.set_yticklabels([n[:25] for n in cross.index], fontsize=9)
for i in range(len(cross.index)):
    for j in range(len(cross.columns)):
        ax.text(j, i, cross.values[i,j], ha='center', va='center',
                fontsize=8, color='white' if cross.values[i,j] > cross.values.max()/2 else 'black')
plt.colorbar(im, ax=ax, label='用户数', shrink=0.8)
ax.set_title('行业-电压等级用户交叉分布', fontsize=15, fontweight='bold')
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图6_行业电压等级热力图.png', dpi=200, bbox_inches='tight')
plt.close()
print('图6 已保存')

# ============================================================
# 图7: 合同容量 vs 日均用电量 散点图
# ============================================================
user_stats = df.groupby('user_id').agg(
    avg_daily=('d_kwh_quantity', 'mean'),
    contract_cap=('contract_cap', 'first'),
    trade_name=('trade_name', 'first')
).reset_index()

# 采样1000个点
sample = user_stats.sample(min(1000, len(user_stats)), random_state=42)

fig, ax = plt.subplots(figsize=(10, 7))
top5_trades = user_stats['trade_name'].value_counts().head(5).index
colors_scatter = ['#e74c3c', '#3498db', '#2ecc71', '#f39c12', '#9b59b6']
for i, trade in enumerate(top5_trades):
    pts = sample[sample['trade_name'] == trade]
    ax.scatter(pts['contract_cap'], pts['avg_daily'], c=colors_scatter[i],
               label=trade[:20], alpha=0.6, s=15, edgecolors='none')

ax.set_xlabel('合同容量 (KVA)', fontsize=12)
ax.set_ylabel('日均用电量 (kWh)', fontsize=12)
ax.set_title('合同容量 vs 日均用电量（按行业着色）', fontsize=15, fontweight='bold')
ax.legend(fontsize=8, loc='lower right')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
plt.tight_layout()
plt.savefig(f'{OUT_DIR}/图7_容量与用电量散点图.png', dpi=200, bbox_inches='tight')
plt.close()
print('图7 已保存')

print(f'\n全部7张图表已保存至: {OUT_DIR}')
