from pathlib import Path
import pandas as pd
from datetime import timedelta
import plotly.express as px
import streamlit as st

st.set_page_config(page_title="LightNet Watch Dashboard", layout="wide")

st.title("LightNet Watch Dashboard")

if st.button("Refresh data"):
    st.rerun()

st.sidebar.header("Data Source")
default_hint = str(Path.home() / "Library/Containers")
logs_path_input = st.sidebar.text_input(
    "Logs folder",
    value=default_hint,
    help="Paste the exact logs folder path from the app (shown in menu).",
)

auto_find = st.sidebar.checkbox("Auto-find LightNetWatch logs", value=True)

logs_path = None
if auto_find:
    candidates = []
    containers_root = Path.home() / "Library" / "Containers"
    if containers_root.exists():
        for sub in containers_root.iterdir():
            if not sub.is_dir():
                continue
            possible = sub / "Data" / "Documents" / "LightNetWatch"
            if possible.exists():
                candidates.append(possible)
    if candidates:
        logs_path = candidates[0]

if logs_path is None:
    if not logs_path_input:
        st.info("Enter the logs folder path shown in the app menu.")
        st.stop()
    logs_path = Path(logs_path_input).expanduser()

if not logs_path.exists():
    st.error("Logs folder not found. Please check the path.")
    st.stop()

csv_files = sorted(logs_path.glob("lightnet_*.csv"))
app_files = sorted(logs_path.glob("lightnet_apps_*.csv"))
if not csv_files:
    st.warning("No CSV files found in the logs folder.")
    st.stop()

@st.cache_data(show_spinner=False)
def load_csvs(files):
    frames = []
    for f in files:
        try:
            df = pd.read_csv(f)
            df["source_file"] = f.name
            frames.append(df)
        except Exception:
            continue
    if not frames:
        return pd.DataFrame()
    df_all = pd.concat(frames, ignore_index=True)
    return df_all

raw = load_csvs(csv_files)
if raw.empty:
    st.warning("No readable CSV data found.")
    st.stop()

apps_raw = load_csvs(app_files) if app_files else pd.DataFrame()

# Normalize columns
if "timestamp_local" in raw.columns:
    ts_col = "timestamp_local"
    raw[ts_col] = pd.to_datetime(raw[ts_col], errors="coerce")
else:
    ts_col = "timestamp_iso"
    raw[ts_col] = pd.to_datetime(raw[ts_col], errors="coerce")

raw = raw.dropna(subset=[ts_col])
raw["date"] = raw[ts_col].dt.date
raw["hour"] = raw[ts_col].dt.hour

# Date range filter
min_date = raw["date"].min()
max_date = raw["date"].max()
date_range = st.sidebar.date_input("Date range", value=(min_date, max_date))
if isinstance(date_range, tuple) and len(date_range) == 2:
    start_date, end_date = date_range
    raw = raw[(raw["date"] >= start_date) & (raw["date"] <= end_date)]

if raw.empty:
    st.warning("No data in the selected date range.")
    st.stop()

# Summary
st.subheader("Summary")
cols = st.columns(4)

total_down = raw["bytes_down_delta"].sum()
total_up = raw["bytes_up_delta"].sum()

cols[0].metric("Total Down", f"{total_down/1024/1024/1024:.2f} GB")
cols[1].metric("Total Up", f"{total_up/1024/1024/1024:.2f} GB")
cols[2].metric("Days", f"{raw['date'].nunique()}")
cols[3].metric("Samples", f"{len(raw)}")

st.caption("Tip: Down = data you received, Up = data you sent.")

# Weekly totals (current week, Monday -> Sunday)
st.subheader("This Week")
today = pd.Timestamp.now().date()
week_start = today - timedelta(days=today.weekday())
week_end = week_start + timedelta(days=6)
week = raw[(raw["date"] >= week_start) & (raw["date"] <= week_end)]
week_down = week["bytes_down_delta"].sum()
week_up = week["bytes_up_delta"].sum()

cols_week = st.columns(3)
cols_week[0].metric("Week Start", str(week_start))
cols_week[1].metric("Down (Week)", f"{week_down/1024/1024/1024:.2f} GB")
cols_week[2].metric("Up (Week)", f"{week_up/1024/1024/1024:.2f} GB")

# Daily totals
st.subheader("Daily Totals")
daily = raw.groupby("date", as_index=False)[["bytes_down_delta", "bytes_up_delta"]].sum()
daily["down_gb"] = daily["bytes_down_delta"] / 1024 / 1024 / 1024
daily["up_gb"] = daily["bytes_up_delta"] / 1024 / 1024 / 1024
fig_daily = px.line(
    daily,
    x="date",
    y=["down_gb", "up_gb"],
    labels={"value": "GB", "variable": "Direction"},
    title="Daily Total (GB)",
)
st.plotly_chart(fig_daily, use_container_width=True)

# Interval chart
st.subheader("Interval Activity")
interval = raw[[ts_col, "bytes_down_delta", "bytes_up_delta"]].copy()
interval = interval.sort_values(ts_col)
interval["down_mb"] = interval["bytes_down_delta"] / 1024 / 1024
interval["up_mb"] = interval["bytes_up_delta"] / 1024 / 1024
fig_interval = px.line(
    interval,
    x=ts_col,
    y=["down_mb", "up_mb"],
    labels={"value": "MB per interval", "variable": "Direction"},
    title="Per-Interval Activity (MB)",
)
st.plotly_chart(fig_interval, use_container_width=True)

# Usage by hour
st.subheader("Usage by Hour (Average)")
hourly = raw.groupby("hour", as_index=False)[["bytes_down_delta", "bytes_up_delta"]].mean()
hourly["down_mb"] = hourly["bytes_down_delta"] / 1024 / 1024
hourly["up_mb"] = hourly["bytes_up_delta"] / 1024 / 1024
fig_hour = px.bar(
    hourly,
    x="hour",
    y=["down_mb", "up_mb"],
    labels={"value": "MB per interval", "variable": "Direction"},
    title="Average Activity by Hour",
)
st.plotly_chart(fig_hour, use_container_width=True)

# Latency trend
if "latency_ms" in raw.columns:
    st.subheader("Latency Trend")
    latency = raw[[ts_col, "latency_ms"]].dropna()
    if not latency.empty:
        fig_lat = px.scatter(latency, x=ts_col, y="latency_ms", title="Latency (ms)")
        st.plotly_chart(fig_lat, use_container_width=True)
    else:
        st.info("No latency samples yet.")

# Outliers
if "is_outlier" in raw.columns:
    st.subheader("Outliers")
    outliers = raw[raw["is_outlier"] == 1]
    st.write(f"Outlier rows: {len(outliers)}")
    if not outliers.empty:
        preview = outliers[[ts_col, "bytes_down_delta", "bytes_up_delta", "latency_ms"]].tail(50)
        preview["down_mb"] = preview["bytes_down_delta"] / 1024 / 1024
        preview["up_mb"] = preview["bytes_up_delta"] / 1024 / 1024
        st.dataframe(preview[[ts_col, "down_mb", "up_mb", "latency_ms"]])

# Top apps
if "top_apps" in raw.columns:
    st.subheader("Top Apps (approx)")
    apps = raw["top_apps"].dropna()
    if not apps.empty:
        st.write("Most active apps (approx, aggregated from samples):")
        def parse_size_to_mb(s):
            s = s.strip()
            if not s:
                return 0.0
            parts = s.split()
            if len(parts) < 2:
                return 0.0
            value = float(parts[0])
            unit = parts[1].upper()
            if unit.startswith("GB"):
                return value * 1024
            if unit.startswith("MB"):
                return value
            if unit.startswith("KB"):
                return value / 1024
            return 0.0

        totals = {}
        for line in apps:
            for entry in str(line).split(","):
                entry = entry.strip()
                if not entry:
                    continue
                chunks = entry.split()
                if len(chunks) < 2:
                    continue
                app_name = " ".join(chunks[:-2]) if chunks[-1].upper().startswith(("KB", "MB", "GB")) else " ".join(chunks[:-1])
                size_str = " ".join(chunks[-2:]) if chunks[-1].upper().startswith(("KB", "MB", "GB")) else chunks[-1]
                totals[app_name] = totals.get(app_name, 0.0) + parse_size_to_mb(size_str)

        if totals:
            top = pd.DataFrame(
                sorted(totals.items(), key=lambda x: x[1], reverse=True),
                columns=["App", "Approx MB"],
            ).head(10)
            st.dataframe(top)
        else:
            st.info("No parsable app samples yet.")
    else:
        st.info("No per-app samples yet.")

st.caption("Note: per-app data is best-effort and depends on system permissions.")

# App breakdown from app-specific log
if not apps_raw.empty:
    st.subheader("Top Apps (from app log)")
    apps_raw["timestamp_local"] = pd.to_datetime(apps_raw.get("timestamp_local"), errors="coerce")
    apps_raw = apps_raw.dropna(subset=["timestamp_local"])
    apps_raw["date"] = apps_raw["timestamp_local"].dt.date
    if isinstance(date_range, tuple) and len(date_range) == 2:
        apps_raw = apps_raw[(apps_raw["date"] >= start_date) & (apps_raw["date"] <= end_date)]

    apps_raw["delta_total"] = apps_raw["delta_in"].fillna(0) + apps_raw["delta_out"].fillna(0)
    top_apps = apps_raw.groupby("app", as_index=False)["delta_total"].sum()
    top_apps["delta_mb"] = top_apps["delta_total"] / 1024 / 1024
    top_apps = top_apps.sort_values("delta_mb", ascending=False).head(10)
    st.dataframe(top_apps[["app", "delta_mb"]])

    # Weekly per-app totals (current week)
    st.subheader("Weekly Per-App Totals (Current Week)")
    week_apps = apps_raw[(apps_raw["date"] >= week_start) & (apps_raw["date"] <= week_end)]
    if not week_apps.empty:
        week_apps["delta_total"] = week_apps["delta_in"].fillna(0) + week_apps["delta_out"].fillna(0)
        week_totals = week_apps.groupby("app", as_index=False)["delta_total"].sum()
        week_totals["delta_gb"] = week_totals["delta_total"] / 1024 / 1024 / 1024
        week_totals = week_totals.sort_values("delta_gb", ascending=False).head(10)
        fig_week = px.bar(
            week_totals,
            x="app",
            y="delta_gb",
            title="Top Apps This Week (GB)",
            labels={"delta_gb": "GB", "app": "App"},
        )
        st.plotly_chart(fig_week, use_container_width=True)
    else:
        st.info("No app samples for the current week yet.")

    # Top app this week (metric card)
    if not week_apps.empty:
        week_totals = week_apps.groupby("app", as_index=False)["delta_total"].sum()
        week_totals["delta_gb"] = week_totals["delta_total"] / 1024 / 1024 / 1024
        week_totals = week_totals.sort_values("delta_gb", ascending=False)
        top_app = week_totals.iloc[0]
        st.metric("Top App This Week", top_app["app"], f"{top_app['delta_gb']:.2f} GB")

    # App usage over time (top N apps)
    st.subheader("App Usage Over Time (Top 5 Apps)")
    if not apps_raw.empty:
        apps_raw["delta_total"] = apps_raw["delta_in"].fillna(0) + apps_raw["delta_out"].fillna(0)
        totals = apps_raw.groupby("app", as_index=False)["delta_total"].sum()
        top5 = totals.sort_values("delta_total", ascending=False).head(5)["app"].tolist()
        trend = apps_raw[apps_raw["app"].isin(top5)].copy()
        trend["delta_mb"] = trend["delta_total"] / 1024 / 1024
        trend = trend.groupby(["date", "app"], as_index=False)["delta_mb"].sum()
        fig_apps = px.line(
            trend,
            x="date",
            y="delta_mb",
            color="app",
            title="Daily App Usage (MB)",
            labels={"delta_mb": "MB", "date": "Date"},
        )
        st.plotly_chart(fig_apps, use_container_width=True)
