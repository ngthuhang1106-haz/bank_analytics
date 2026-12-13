"""
Build the 3 README charts straight from the dbt marts in dev.duckdb.
Run from the dbt project folder:  python analysis/make_charts.py
Each chart's title states the finding, not the chart type.
"""
from pathlib import Path

import duckdb
import matplotlib.pyplot as plt

# ---- Style: one accent colour per chart, everything else grey ----
INK, INK_2 = "#191919", "#666666"
GRID, AXIS = "#e7e7e7", "#c2c2c2"
NEUTRAL = "#b8b8b8"      # bars that are just context
BLUE = "#257de0"         # the trend / focus series
ORANGE = "#f47230"       # branches with no adviser
RED = "#dc3c3d"          # at risk

plt.rcParams.update({
    "font.family": "sans-serif",
    "font.size": 11,
    "text.color": INK,
    "axes.labelcolor": INK_2,
    "axes.edgecolor": AXIS,
    "xtick.color": INK_2,
    "ytick.color": INK_2,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "axes.grid.axis": "y",
    "grid.color": GRID,
    "grid.linewidth": 0.8,
    "axes.axisbelow": True,
})

CRORE = 1e7
OUT = Path("images")
OUT.mkdir(exist_ok=True)
con = duckdb.connect("dev.duckdb", read_only=True)


def title(fig, headline, subtitle):
    fig.text(0.02, 0.97, headline, fontsize=15, fontweight="bold", va="top")
    fig.text(0.02, 0.905, subtitle, fontsize=11, color=INK_2, va="top")


def footnote(fig, text):
    fig.text(0.02, 0.015, text, fontsize=9, color=INK_2)


# ---------------------------------------------------------------------
# Chart 1 - Finding #1: advisers vs branch funds
# ---------------------------------------------------------------------
rows = con.sql("""
    select advisers,
           count(*)                     as branches,
           avg(total_fua)               as avg_fua,
           avg(fua_per_adviser)         as avg_fua_per_adviser
    from mart_branch_performance
    group by advisers
    order by advisers
""").fetchall()

advisers = [r[0] for r in rows]
branches = [r[1] for r in rows]
avg_fua = [float(r[2]) / CRORE for r in rows]
fua_per_adv = [float(r[3] or 0) / CRORE for r in rows]
x = [str(a) for a in advisers]

fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12, 5.2))
fig.subplots_adjust(top=0.76, bottom=0.22, wspace=0.25, left=0.06, right=0.98)
title(fig,
      "Branch funds stay flat whatever the adviser headcount",
      "So every extra adviser dilutes funds per adviser - while 28 branches have none at all")

colors = [ORANGE if a == 0 else NEUTRAL for a in advisers]
ax1.bar(x, avg_fua, color=colors, width=0.7, edgecolor="white", linewidth=2)
ax1.set_title("Average funds per branch (₹ crore)", loc="left", fontsize=11, color=INK_2)
ax1.set_xlabel("Advisers at the branch  (n = number of branches)")
ax1.set_ylim(0, max(avg_fua) * 1.15)
ax1.set_xticks(range(len(x)))
ax1.set_xticklabels([f"{a}\nn={n}" for a, n in zip(advisers, branches)])
ax1.get_xticklabels()[0].set_color(ORANGE)
ax1.get_xticklabels()[0].set_fontweight("bold")
ax1.text(0, avg_fua[0] + max(avg_fua) * 0.03, "No\nadviser", ha="center", va="bottom",
         fontsize=9, color=ORANGE, fontweight="bold")

ax2.bar(x[1:], fua_per_adv[1:], color=BLUE, width=0.7, edgecolor="white", linewidth=2)
ax2.set_title("Funds per adviser (₹ crore)", loc="left", fontsize=11, color=INK_2)
ax2.set_xlabel("Advisers at the branch")
for xi, v in zip(x[1:], fua_per_adv[1:]):
    ax2.text(xi, v + max(fua_per_adv) * 0.02, f"{v:.2f}", ha="center", fontsize=9, color=INK)

footnote(fig, "Source: mart_branch_performance. Funds = balances in Active + Dormant accounts. Synthetic banking dataset.")
fig.savefig(OUT / "chart1_advisers.png", dpi=200)
plt.close(fig)

# ---------------------------------------------------------------------
# Chart 2 - Finding #2: net flows over time
# ---------------------------------------------------------------------
rows = con.sql("""
    with m as (
        select flow_month, sum(net_flows) as net_flows
        from mart_monthly_flows
        group by flow_month
    )
    select flow_month,
           net_flows,
           avg(net_flows) over (order by flow_month rows between 11 preceding and current row) as rolling_12m,
           count(*)       over (order by flow_month rows between 11 preceding and current row) as months_in_window
    from m
    order by flow_month
""").fetchall()

months = [r[0] for r in rows]
monthly = [float(r[1]) / CRORE for r in rows]
rolling = [float(r[2]) / CRORE if r[3] == 12 else None for r in rows]   # only once 12 months exist

fig, ax = plt.subplots(figsize=(12, 5.2))
fig.subplots_adjust(top=0.78, bottom=0.14, left=0.07, right=0.88)
title(fig,
      "Net flows hover around zero: the bank is holding funds, not growing them",
      "Client money in minus money out, all branches (₹ crore). Grey = each month, blue = 12-month average")

ax.axhline(0, color=AXIS, linewidth=1.2, zorder=1)
ax.plot(months, monthly, color=NEUTRAL, linewidth=1.2, zorder=2)
ax.plot(months, rolling, color=BLUE, linewidth=2.2, zorder=3)
last_roll = next(v for v in reversed(rolling) if v is not None)
ax.text(months[-1], last_roll, "  12-month\n  average", color=BLUE, va="center", fontsize=10, fontweight="bold")
lim = max(abs(v) for v in monthly) * 1.15
ax.set_ylim(-lim, lim)

footnote(fig, "Source: mart_monthly_flows. Net flows = deposits + transfers in - withdrawals - transfers out (interest and fees excluded). Synthetic banking dataset.")
fig.savefig(OUT / "chart2_net_flows.png", dpi=200)
plt.close(fig)

# ---------------------------------------------------------------------
# Chart 3 - Finding #3: who is at risk
# ---------------------------------------------------------------------
rows = con.sql("""
    select value_tier,
           sum(case when retention_status = 'Active'  then total_fua else 0 end) as active_fua,
           sum(case when retention_status = 'At risk' then total_fua else 0 end) as at_risk_fua,
           count(case when retention_status = 'At risk' then 1 end)            as at_risk_clients
    from mart_clients
    group by value_tier
    order by value_tier desc
""").fetchall()

tiers = [r[0].split(". ")[1] + " of clients" for r in rows]
active = [float(r[1]) / CRORE for r in rows]
at_risk = [float(r[2]) / CRORE for r in rows]
n_risk = [r[3] for r in rows]

fig, ax = plt.subplots(figsize=(12, 4.8))
fig.subplots_adjust(top=0.74, bottom=0.2, left=0.17, right=0.97)
title(fig,
      "Most money at risk sits with the middle 40% of clients",
      "Client funds by value tier (₹ crore) - red = all accounts dormant or no transaction in 12 months")

ax.grid(axis="y", visible=False)
ax.grid(axis="x", color=GRID)
ax.barh(tiers, active, color=NEUTRAL, height=0.6, edgecolor="white", linewidth=2, label="Active")
ax.barh(tiers, at_risk, left=active, color=RED, height=0.6, edgecolor="white", linewidth=2, label="At risk")
for t, a, r, n in zip(tiers, active, at_risk, n_risk):
    ax.text(a + r + max(active) * 0.01, t, f"₹{r:.1f} cr at risk ({n:,} clients)",
            va="center", fontsize=10, color=INK, fontweight="bold")
ax.set_xlim(0, max(a + r for a, r in zip(active, at_risk)) * 1.35)
ax.legend(loc="lower right", frameon=False, ncol=2)

footnote(fig, "Source: mart_clients. Value tier = clients ranked by funds held. Synthetic banking dataset.")
fig.savefig(OUT / "chart3_at_risk.png", dpi=200)
plt.close(fig)

print("Saved 3 charts to", OUT.resolve())