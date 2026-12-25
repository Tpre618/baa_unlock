# Compare complete, uninterrupted charge / discharge sessions only.
BEGIN { FS = "," }
function reset_cycle() {
    phase = ""
    full_since = last_time = 0
    flags = ""
    delete seen
}
function flag(s) {
    if (!seen[s]++) flags = flags " " s
}
function begin_charge() {
    reset_cycle()
    phase = "充电"
    group = $3
    start_soc = $6
    peak = $5
    if ($6 > 15) flag("高于15%起充")
    if (group == "fallback") flag("原厂接管")
    else if (group != "stock" && group != "paused") flag("服务状态未知")
}
function summary(end_soc,    mah) {
    mah = (initial - $9) / 1000
    printf "放电至 %s%%  %.1f mAh  约 %.2f Wh  最高温 %.1f°C\n", end_soc, mah, wh, peak/10
    if (end_soc != 15 || mah <= 0 || wh <= 0) flag("终点或计量异常")
    if (flags != "") print "仅供观察：" flags
    else {
        count[group]++
        charge[group] += mah
        energy[group] += wh
    }
    reset_cycle()
}
NR == 1 { next }
NF != 19 || $1 !~ /^[0-9]+$/ { if (phase) flag("记录残缺"); next }
{
    if ($2 == "start") {
        if (phase) print "采样重启，前段记录已截断"
        reset_cycle()
    }
    latest = $1 "  " $3 "  " $4 "  " $6 "%  " $5/10 "°C"
    if ($2 == "temperature guard") print $1, "触发温度保护", $5/10 "°C"
    if ($4 == "Charging" && phase == "放电") {
        print "中途补电，上一轮不计入对照"
        reset_cycle()
    }
    if (!phase && ($4 == "Charging" || $4 == "Full")) begin_charge()
    if (!phase) next
    if (last_time && ($1 < last_time || $1-last_time > 1800)) flag("采样间隔异常")
    last_time = $1
    if ($3 != group) flag("混合策略")
    if ($2 != "start" && $2 != "sample" && $2 != "transition") flag($2)
    if ($5+0 > peak+0) peak = $5
    if ($19 != "" && $19 != -999) flag("温度模拟")
    if ($5 !~ /^-?[0-9]+$/ || $6 !~ /^[0-9]+$/ || $9+0 <= 0 || $10+0 <= 0) {
        flag("关键读数缺失")
        next
    }
    if ($4 == "Full" && $6 == 100 && phase != "放电") {
        if (!full_since) full_since = $1
        if ($1-full_since >= 45) {
            if (phase != "满充") print $1, group, "起充", start_soc "% → 满充"
            phase = "满充"
            initial = prev_counter = $9
            prev_voltage = $10
            wh = 0
            full = "FCC=" $8/1000 "mAh RM=" ($12 == "" ? "?" : $12/1000) "mAh Qmax=" $13 " Raw=" $7 " FC=" $14 " 电压=" $10/1000 "mV"
        }
        next
    }
    full_since = 0
    if ($4 == "Charging" && phase == "满充") phase = "充电"
    if ($4 == "Discharging" && phase == "充电") {
        print "未连续观察到满充，起充", start_soc "%", flags
        reset_cycle()
        next
    }
    if ($4 == "Discharging" && phase == "满充") {
        print full
        phase = "放电"
    }
    if (phase == "放电") {
        if ($4 != "Discharging") flag("放电中断")
        wh += (prev_counter - $9) * (prev_voltage + $10) / 2e12
        prev_counter = $9
        prev_voltage = $10
        if ($6 <= 15) summary($6)
    }
}
END {
    if (phase) print "当前阶段：" phase, group, flags
    if (phase == "满充") print full
    print "最新采样：", latest
    a = count["stock"] + 0
    b = count["paused"] + 0
    print "有效轮次：原厂", a, "暂停", b
    if (a && b) printf "暂停组减原厂组（均值）：%+.1f mAh  %+.2f Wh\n", charge["paused"]/b-charge["stock"]/a, energy["paused"]/b-energy["stock"]/a
    else print "等待两组完整数据"
}
