// ============================================================
//  CPU Monitor Dashboard — Main Application
//  Real-time system monitoring with charts and tables
// ============================================================

const API_BASE = 'http://localhost:8765';
const POLL_INTERVAL = 3000;
const FULL_POLL_INTERVAL = 10000;
const CHART_MAX_POINTS = 60;

// ============================================================
//  State
// ============================================================

const state = {
    connected: false,
    lastData: null,
    cpuHistory: [],
    freqHistory: [],
    timeLabels: [],
    currentSort: 'cpu',
    currentTab: 'processes',
    fullData: null,
};

// ============================================================
//  DOM References
// ============================================================

const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => document.querySelectorAll(sel);

const dom = {
    connectionStatus: $('#connectionStatus'),
    statusText: $('.status-text'),
    lastUpdate: $('#lastUpdate'),
    errorBanner: $('#errorBanner'),
    cpuLoad: $('#cpuLoad'),
    cpuName: $('#cpuName'),
    cpuArc: $('#cpuArc'),
    cpuFreq: $('#cpuFreq'),
    cpuFreqDetail: $('#cpuFreqDetail'),
    freqBar: $('#freqBar'),
    freqMaxLabel: $('#freqMaxLabel'),
    memUsed: $('#memUsed'),
    memDetail: $('#memDetail'),
    memArc: $('#memArc'),
    memPercent: $('#memPercent'),
    coreCount: $('#coreCount'),
    threadCount: $('#threadCount'),
    powerPlan: $('#powerPlan'),
    processCount: $('#processCount'),
    cpuChart: $('#cpuChart'),
    processBody: $('#processBody'),
    serviceBody: $('#serviceBody'),
    scheduledBody: $('#scheduledBody'),
    startupBody: $('#startupBody'),
    suspectsGrid: $('#suspectsGrid'),
    processBadge: $('#processBadge'),
    serviceBadge: $('#serviceBadge'),
    processSearch: $('#processSearch'),
    serviceSearch: $('#serviceSearch'),
};

// ============================================================
//  Canvas Chart
// ============================================================

class MiniChart {
    constructor(canvas) {
        this.canvas = canvas;
        this.ctx = canvas.getContext('2d');
        this.resize();
        window.addEventListener('resize', () => this.resize());
    }

    resize() {
        const rect = this.canvas.parentElement.getBoundingClientRect();
        const dpr = window.devicePixelRatio || 1;
        this.canvas.width = rect.width * dpr;
        this.canvas.height = rect.height * dpr;
        this.ctx.scale(dpr, dpr);
        this.w = rect.width;
        this.h = rect.height;
    }

    draw(cpuData, freqData, labels) {
        const ctx = this.ctx;
        const w = this.w;
        const h = this.h;
        const pad = { top: 10, right: 10, bottom: 25, left: 40 };
        const cw = w - pad.left - pad.right;
        const ch = h - pad.top - pad.bottom;

        ctx.clearRect(0, 0, w * 2, h * 2);

        if (cpuData.length < 2) {
            ctx.fillStyle = 'rgba(255,255,255,0.15)';
            ctx.font = '13px Inter, sans-serif';
            ctx.textAlign = 'center';
            ctx.fillText('Veri toplanıyor...', w / 2, h / 2);
            return;
        }

        const len = cpuData.length;
        const xStep = cw / (len - 1);

        // Grid lines + Y labels
        ctx.strokeStyle = 'rgba(255,255,255,0.04)';
        ctx.lineWidth = 1;
        for (let i = 0; i <= 4; i++) {
            const y = pad.top + (ch / 4) * i;
            ctx.beginPath();
            ctx.moveTo(pad.left, y);
            ctx.lineTo(w - pad.right, y);
            ctx.stroke();
            ctx.fillStyle = 'rgba(255,255,255,0.2)';
            ctx.font = '10px JetBrains Mono, monospace';
            ctx.textAlign = 'right';
            ctx.fillText((100 - i * 25) + '%', pad.left - 6, y + 3);
        }

        // X labels
        ctx.fillStyle = 'rgba(255,255,255,0.15)';
        ctx.font = '10px JetBrains Mono, monospace';
        ctx.textAlign = 'center';
        const labelStep = Math.max(1, Math.floor(len / 6));
        for (let i = 0; i < len; i += labelStep) {
            const x = pad.left + i * xStep;
            ctx.fillText(labels[i] || '', x, h - 5);
        }

        // Frequency fill
        const maxFreq = 6000;
        ctx.beginPath();
        for (let i = 0; i < len; i++) {
            const x = pad.left + i * xStep;
            const y = pad.top + ch * (1 - freqData[i] / maxFreq);
            i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y);
        }
        const lastXF = pad.left + (len - 1) * xStep;
        ctx.lineTo(lastXF, pad.top + ch);
        ctx.lineTo(pad.left, pad.top + ch);
        ctx.closePath();
        const fg = ctx.createLinearGradient(0, pad.top, 0, pad.top + ch);
        fg.addColorStop(0, 'rgba(251, 191, 36, 0.12)');
        fg.addColorStop(1, 'rgba(251, 191, 36, 0)');
        ctx.fillStyle = fg;
        ctx.fill();

        // Frequency line
        ctx.beginPath();
        for (let i = 0; i < len; i++) {
            const x = pad.left + i * xStep;
            const y = pad.top + ch * (1 - freqData[i] / maxFreq);
            i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y);
        }
        ctx.strokeStyle = 'rgba(251, 191, 36, 0.5)';
        ctx.lineWidth = 1.5;
        ctx.stroke();

        // CPU fill
        ctx.beginPath();
        for (let i = 0; i < len; i++) {
            const x = pad.left + i * xStep;
            const y = pad.top + ch * (1 - cpuData[i] / 100);
            i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y);
        }
        const lastX = pad.left + (len - 1) * xStep;
        ctx.lineTo(lastX, pad.top + ch);
        ctx.lineTo(pad.left, pad.top + ch);
        ctx.closePath();
        const cg = ctx.createLinearGradient(0, pad.top, 0, pad.top + ch);
        cg.addColorStop(0, 'rgba(99, 102, 241, 0.25)');
        cg.addColorStop(1, 'rgba(99, 102, 241, 0)');
        ctx.fillStyle = cg;
        ctx.fill();

        // CPU line
        ctx.beginPath();
        for (let i = 0; i < len; i++) {
            const x = pad.left + i * xStep;
            const y = pad.top + ch * (1 - cpuData[i] / 100);
            i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y);
        }
        const lg = ctx.createLinearGradient(0, 0, w, 0);
        lg.addColorStop(0, '#6366f1');
        lg.addColorStop(1, '#a78bfa');
        ctx.strokeStyle = lg;
        ctx.lineWidth = 2;
        ctx.stroke();

        // Current value dot
        const lastCpuY = pad.top + ch * (1 - cpuData[len - 1] / 100);
        ctx.beginPath();
        ctx.arc(lastX, lastCpuY, 4, 0, Math.PI * 2);
        ctx.fillStyle = '#a78bfa';
        ctx.fill();
        ctx.beginPath();
        ctx.arc(lastX, lastCpuY, 8, 0, Math.PI * 2);
        ctx.fillStyle = 'rgba(167, 139, 250, 0.2)';
        ctx.fill();
    }
}

let chart;

// ============================================================
//  API Fetching
// ============================================================

async function fetchQuick() {
    try {
        const res = await fetch(API_BASE + '/api/quick', {
            signal: AbortSignal.timeout(5000)
        });
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const data = await res.json();
        setConnected(true);
        updateQuickData(data);
        return data;
    } catch (err) {
        setConnected(false);
        return null;
    }
}

async function fetchFull() {
    try {
        const res = await fetch(API_BASE + '/api/snapshot', {
            signal: AbortSignal.timeout(15000)
        });
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const data = await res.json();
        setConnected(true);
        state.fullData = data;
        updateFullData(data);
        return data;
    } catch (err) {
        setConnected(false);
        return null;
    }
}

// ============================================================
//  Connection Status
// ============================================================

function setConnected(connected) {
    state.connected = connected;
    const cls = connected ? 'connected' : 'disconnected';
    dom.connectionStatus.className = 'connection-status ' + cls;
    dom.statusText.textContent = connected ? 'Bagli' : 'Baglanti yok';

    if (connected) {
        dom.errorBanner.classList.remove('visible');
    } else {
        dom.errorBanner.classList.add('visible');
    }
}

// ============================================================
//  Quick Data Update (every 3s)
// ============================================================

function updateQuickData(data) {
    const now = new Date();
    dom.lastUpdate.textContent = now.toLocaleTimeString('tr-TR');

    // CPU Load
    const load = data.cpuLoad || 0;
    dom.cpuLoad.textContent = load;
    dom.cpuLoad.className = 'stat-value ' + getCpuClass(load);

    // CPU Gauge Arc
    const arcLen = (load / 100) * 251;
    dom.cpuArc.setAttribute('stroke-dasharray', arcLen + ' 251');

    // Frequency
    const freq = data.currentMHz || 0;
    dom.cpuFreq.textContent = freq;

    // Chart data
    const timeStr = now.toLocaleTimeString('tr-TR', {
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit'
    });
    state.cpuHistory.push(load);
    state.freqHistory.push(freq);
    state.timeLabels.push(timeStr);

    if (state.cpuHistory.length > CHART_MAX_POINTS) {
        state.cpuHistory.shift();
        state.freqHistory.shift();
        state.timeLabels.shift();
    }

    if (chart) {
        chart.draw(state.cpuHistory, state.freqHistory, state.timeLabels);
    }

    // Process table
    if (data.processes) {
        updateProcessTable(data.processes);
        dom.processBadge.textContent = data.processes.length;
    }
}

// ============================================================
//  Full Data Update (every 10s)
// ============================================================

function updateFullData(data) {
    // CPU Info
    if (data.cpu) {
        dom.cpuName.textContent = data.cpu.name || '—';
        dom.coreCount.textContent = data.cpu.cores || '—';
        dom.threadCount.textContent = data.cpu.logicalProcessors || '—';

        const maxMHz = data.cpu.maxMHz || 2700;
        dom.freqMaxLabel.textContent = maxMHz + ' MHz';

        const freqPct = Math.min(100, (data.cpu.currentMHz / 5500) * 100);
        dom.freqBar.style.width = freqPct + '%';
        dom.cpuFreqDetail.textContent = 'Maks: ' + maxMHz + ' MHz | ' +
            data.cpu.cores + 'C/' + data.cpu.logicalProcessors + 'T';
    }

    // Memory
    if (data.memory) {
        dom.memUsed.textContent = (data.memory.usedGB || 0).toFixed(1);
        dom.memDetail.textContent = (data.memory.freeGB || 0).toFixed(1) +
            ' GB bos / ' + (data.memory.totalGB || 0).toFixed(1) + ' GB toplam';
        dom.memPercent.textContent = (data.memory.usedPercent || 0) + '%';

        const memArcLen = ((data.memory.usedPercent || 0) / 100) * 251;
        dom.memArc.setAttribute('stroke-dasharray', memArcLen + ' 251');
    }

    // Power Plan
    if (data.powerPlan) {
        dom.powerPlan.textContent = data.powerPlan;
    }

    // Process count
    if (data.processes) {
        dom.processCount.textContent = data.processes.length;
    }

    // Services
    if (data.services) {
        updateServiceTable(data.services);
        dom.serviceBadge.textContent = data.services.length;
    }

    // Scheduled Tasks
    if (data.scheduledTasks) {
        updateScheduledTable(data.scheduledTasks);
    }

    // Startup Items
    if (data.startupItems) {
        updateStartupTable(data.startupItems);
    }

    // Suspects
    if (data.processes) {
        updateSuspects(data.processes);
    }
}

// ============================================================
//  Process Table
// ============================================================

function updateProcessTable(processes) {
    var searchEl = dom.processSearch;
    var searchTerm = (searchEl && searchEl.value) ? searchEl.value.toLowerCase() : '';

    var filtered = processes.filter(function (p) {
        if (!searchTerm) return true;
        var nameMatch = p.name.toLowerCase().indexOf(searchTerm) >= 0;
        var pathMatch = (p.path || '').toLowerCase().indexOf(searchTerm) >= 0;
        return nameMatch || pathMatch;
    });

    // Sort
    if (state.currentSort === 'cpu') {
        filtered.sort(function (a, b) { return (b.cpuPercent || 0) - (a.cpuPercent || 0); });
    } else if (state.currentSort === 'ram') {
        filtered.sort(function (a, b) { return (b.ramMB || 0) - (a.ramMB || 0); });
    } else if (state.currentSort === 'name') {
        filtered.sort(function (a, b) { return a.name.localeCompare(b.name); });
    }

    var rows = [];
    for (var i = 0; i < filtered.length; i++) {
        var p = filtered[i];
        var cpu = p.cpuPercent || 0;
        var cpuClass = cpu > 20 ? 'high' : (cpu > 5 ? 'mid' : 'low');
        var barWidth = Math.min(100, cpu * 2);
        var path = p.path ? shortenPath(p.path) : '—';

        rows.push(
            '<tr>' +
            '<td><span class="process-name">' + escapeHtml(p.name) + '</span></td>' +
            '<td><span class="pid-badge">' + p.pid + '</span></td>' +
            '<td><div class="cpu-bar-cell">' +
            '<span class="cpu-' + cpuClass + '">' + cpu.toFixed(1) + '%</span>' +
            '<div class="cpu-bar-mini"><div class="cpu-bar-fill ' + cpuClass + '" style="width:' + barWidth + '%"></div></div>' +
            '</div></td>' +
            '<td>' + (p.ramMB || 0).toFixed(1) + '</td>' +
            '<td>' + (p.threads || '—') + '</td>' +
            '<td><span class="process-path" title="' + escapeHtml(p.path || '') + '">' + escapeHtml(path) + '</span></td>' +
            '</tr>'
        );
    }

    dom.processBody.innerHTML = rows.join('') ||
        '<tr><td colspan="6" class="no-data"><p>Islem bulunamadi</p></td></tr>';
}

// ============================================================
//  Service Table
// ============================================================

function updateServiceTable(services) {
    var searchEl = dom.serviceSearch;
    var searchTerm = (searchEl && searchEl.value) ? searchEl.value.toLowerCase() : '';

    var filtered = services.filter(function (s) {
        if (!searchTerm) return true;
        return s.name.toLowerCase().indexOf(searchTerm) >= 0 ||
            (s.displayName || '').toLowerCase().indexOf(searchTerm) >= 0;
    });

    filtered.sort(function (a, b) {
        return (a.displayName || a.name).localeCompare(b.displayName || b.name);
    });

    var rows = [];
    for (var i = 0; i < filtered.length; i++) {
        var s = filtered[i];
        var startClass = s.startMode === 'Auto' ? 'auto' : 'manual';
        rows.push(
            '<tr>' +
            '<td><span class="process-name">' + escapeHtml(s.name) + '</span></td>' +
            '<td>' + escapeHtml(s.displayName || '—') + '</td>' +
            '<td><span class="pid-badge">' + s.pid + '</span></td>' +
            '<td><span class="service-status ' + startClass + '">' + s.startMode + '</span></td>' +
            '</tr>'
        );
    }

    dom.serviceBody.innerHTML = rows.join('') ||
        '<tr><td colspan="4" class="no-data"><p>Servis bulunamadi</p></td></tr>';
}

// ============================================================
//  Scheduled Tasks Table
// ============================================================

function updateScheduledTable(tasks) {
    var rows = [];
    for (var i = 0; i < tasks.length; i++) {
        var t = tasks[i];
        rows.push(
            '<tr>' +
            '<td><span class="process-name">' + escapeHtml(t.name) + '</span></td>' +
            '<td><span class="process-path">' + escapeHtml(t.path || '') + '</span></td>' +
            '<td><span class="service-status running">' + t.state + '</span></td>' +
            '</tr>'
        );
    }
    dom.scheduledBody.innerHTML = rows.join('') ||
        '<tr><td colspan="3" class="no-data"><p>Aktif gorev yok</p></td></tr>';
}

// ============================================================
//  Startup Table
// ============================================================

function updateStartupTable(items) {
    var rows = [];
    for (var i = 0; i < items.length; i++) {
        var item = items[i];
        rows.push(
            '<tr>' +
            '<td><span class="process-name">' + escapeHtml(item.name) + '</span></td>' +
            '<td><span class="process-path" title="' + escapeHtml(item.command || '') + '">' +
            escapeHtml(shortenPath(item.command || '')) + '</span></td>' +
            '<td>' + escapeHtml(item.location || '—') + '</td>' +
            '</tr>'
        );
    }
    dom.startupBody.innerHTML = rows.join('') ||
        '<tr><td colspan="3" class="no-data"><p>Baslangic ogesi yok</p></td></tr>';
}

// ============================================================
//  Suspects Analysis
// ============================================================

var SUSPECT_DEFS = [
    {
        patterns: ['DCv2'],
        name: 'MSI Center (DCv2)',
        desc: 'Surekli sensor yoklama yaparak CPU saat hizini yuksek tutar.',
        level: 'critical',
        category: 'MSI'
    },
    {
        patterns: ['LEDKeeper'],
        name: 'LED Keeper',
        desc: 'USB uzerinden LED donanımini surekli yoklar. RGB aydinlatma kontrolu.',
        level: 'critical',
        category: 'MSI'
    },
    {
        patterns: ['nvcontainer'],
        name: 'NVIDIA Container',
        desc: 'GeForce Experience telemetri ve overlay backend servisleri.',
        level: 'critical',
        category: 'NVIDIA'
    },
    {
        patterns: ['NVIDIA Overlay'],
        name: 'NVIDIA Overlay',
        desc: 'Oyun ici overlay. Kullanmiyorsaniz kapatilabilir.',
        level: 'warning',
        category: 'NVIDIA'
    },
    {
        patterns: ['NahimicSvc'],
        name: 'Nahimic Audio',
        desc: 'Yazilimsal ses efekti servisi. Surekli audio hook yaparak CPU tuketir.',
        level: 'warning',
        category: 'Audio'
    },
    {
        patterns: ['nvsphelper'],
        name: 'NVIDIA Steam Helper',
        desc: 'NVIDIA-Steam entegrasyonu. Genellikle gereksiz.',
        level: 'info',
        category: 'NVIDIA'
    },
    {
        patterns: ['OmApSvcBroker'],
        name: 'MSI OmApSvc Broker',
        desc: 'MSI Center broker servisi. Arka planda surekli calisir.',
        level: 'warning',
        category: 'MSI'
    },
    {
        patterns: ['SearchIndexer'],
        name: 'Windows Search Indexer',
        desc: 'Dosya indeksleme servisi. Yogun disk/CPU kullanabilir.',
        level: 'info',
        category: 'Windows'
    },
    {
        patterns: ['MsMpEng'],
        name: 'Windows Defender',
        desc: 'Antivirus servisi. Arka plan taramalari CPU kullanabilir.',
        level: 'info',
        category: 'Windows'
    },
    {
        patterns: ['Mystic_Light', 'MysticLight'],
        name: 'Mystic Light Service',
        desc: 'MSI RGB aydinlatma servisi. USB polling yapar.',
        level: 'critical',
        category: 'MSI'
    },
    {
        patterns: ['iGoSwServer'],
        name: 'intelliGo Audio Server',
        desc: 'Intel audio servisi. Nahimic ile birlikte calisir.',
        level: 'warning',
        category: 'Audio'
    },
    {
        patterns: ['audiodg'],
        name: 'Windows Audio Device Graph',
        desc: 'Windows ses sistemi. Efekt servisleri yuku artirir.',
        level: 'info',
        category: 'Audio'
    }
];

function updateSuspects(processes) {
    var found = [];
    var levelLabels = { critical: 'Kritik', warning: 'Uyari', info: 'Bilgi' };
    var levelOrder = { critical: 0, warning: 1, info: 2 };

    for (var d = 0; d < SUSPECT_DEFS.length; d++) {
        var def = SUSPECT_DEFS[d];
        var matched = [];

        for (var pi = 0; pi < processes.length; pi++) {
            var proc = processes[pi];
            for (var pp = 0; pp < def.patterns.length; pp++) {
                if (proc.name.toLowerCase().indexOf(def.patterns[pp].toLowerCase()) >= 0) {
                    matched.push(proc);
                    break;
                }
            }
        }

        if (matched.length > 0) {
            var totalCpu = 0;
            var totalRam = 0;
            for (var m = 0; m < matched.length; m++) {
                totalCpu += (matched[m].cpuPercent || 0);
                totalRam += (matched[m].ramMB || 0);
            }
            found.push({
                name: def.name,
                desc: def.desc,
                level: def.level,
                category: def.category,
                count: matched.length,
                totalCpu: totalCpu.toFixed(1),
                totalRam: totalRam.toFixed(1)
            });
        }
    }

    found.sort(function (a, b) {
        return levelOrder[a.level] - levelOrder[b.level];
    });

    var cards = [];
    for (var i = 0; i < found.length; i++) {
        var s = found[i];
        cards.push(
            '<div class="suspect-card ' + s.level + '">' +
            '<div class="suspect-header">' +
            '<span class="suspect-name">' + escapeHtml(s.name) + '</span>' +
            '<span class="suspect-badge ' + s.level + '">' + levelLabels[s.level] + '</span>' +
            '</div>' +
            '<div class="suspect-desc">' + escapeHtml(s.desc) + '</div>' +
            '<div class="suspect-stats">' +
            '<span class="suspect-stat"><span class="suspect-stat-label">CPU:</span> ' + s.totalCpu + '%</span>' +
            '<span class="suspect-stat"><span class="suspect-stat-label">RAM:</span> ' + s.totalRam + ' MB</span>' +
            '<span class="suspect-stat"><span class="suspect-stat-label">Islem:</span> ' + s.count + 'x</span>' +
            '<span class="suspect-stat"><span class="suspect-stat-label">Kategori:</span> ' + s.category + '</span>' +
            '</div>' +
            '</div>'
        );
    }

    dom.suspectsGrid.innerHTML = cards.join('') ||
        '<div class="no-data"><p>Supheli islem bulunamadi</p></div>';
}

// ============================================================
//  Helpers
// ============================================================

function getCpuClass(val) {
    if (val > 50) return 'cpu-high';
    if (val > 20) return 'cpu-mid';
    return 'cpu-low';
}

function escapeHtml(str) {
    var s = String(str);
    return s.replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#039;');
}

function shortenPath(path) {
    if (!path || path.length < 60) return path;
    var parts = path.replace(/\\/g, '/').split('/');
    if (parts.length <= 3) return path;
    return '.../' + parts.slice(-3).join('/');
}

// ============================================================
//  Tab Switching
// ============================================================

function initTabs() {
    var btns = $$('.tab-btn');
    for (var i = 0; i < btns.length; i++) {
        btns[i].addEventListener('click', function () {
            var tab = this.getAttribute('data-tab');
            state.currentTab = tab;

            var allBtns = $$('.tab-btn');
            for (var j = 0; j < allBtns.length; j++) {
                allBtns[j].classList.remove('active');
            }
            this.classList.add('active');

            var allTabs = $$('.tab-content');
            for (var k = 0; k < allTabs.length; k++) {
                allTabs[k].classList.remove('active');
            }
            var target = document.getElementById('tab-' + tab);
            if (target) target.classList.add('active');
        });
    }
}

// ============================================================
//  Sort Controls
// ============================================================

function initSort() {
    var btns = $$('.sort-btn');
    for (var i = 0; i < btns.length; i++) {
        btns[i].addEventListener('click', function () {
            state.currentSort = this.getAttribute('data-sort');

            var allBtns = $$('.sort-btn');
            for (var j = 0; j < allBtns.length; j++) {
                allBtns[j].classList.remove('active');
            }
            this.classList.add('active');

            if (state.lastData && state.lastData.processes) {
                updateProcessTable(state.lastData.processes);
            }
        });
    }
}

// ============================================================
//  Search
// ============================================================

function initSearch() {
    if (dom.processSearch) {
        dom.processSearch.addEventListener('input', function () {
            if (state.lastData && state.lastData.processes) {
                updateProcessTable(state.lastData.processes);
            }
        });
    }
    if (dom.serviceSearch) {
        dom.serviceSearch.addEventListener('input', function () {
            if (state.fullData && state.fullData.services) {
                updateServiceTable(state.fullData.services);
            }
        });
    }
}

// ============================================================
//  Polling
// ============================================================

async function startPolling() {
    // Initial full fetch
    var fullData = await fetchFull();
    if (fullData) {
        state.lastData = { processes: fullData.processes };
        updateQuickData({
            cpuLoad: fullData.cpu ? fullData.cpu.loadPercent : 0,
            currentMHz: fullData.cpu ? fullData.cpu.currentMHz : 0,
            processes: fullData.processes
        });
    }

    // Quick poll every 3s
    setInterval(async function () {
        var data = await fetchQuick();
        if (data) {
            state.lastData = data;
        }
    }, POLL_INTERVAL);

    // Full poll every 10s
    setInterval(async function () {
        await fetchFull();
    }, FULL_POLL_INTERVAL);
}

// ============================================================
//  Initialize
// ============================================================

function init() {
    chart = new MiniChart(dom.cpuChart);
    initTabs();
    initSort();
    initSearch();
    startPolling();
}

document.addEventListener('DOMContentLoaded', init);
