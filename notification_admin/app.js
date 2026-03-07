// ============================================================
// ICU Notification Center — App Logic
// Uses Supabase JS SDK to insert notifications & listen for changes
// ============================================================

// ─── Supabase Configuration ─────────────────────────────────
// These match your Flutter app's Supabase credentials
const SUPABASE_URL = 'https://nvdcqitfaipuzlqkyuep.supabase.co';
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im52ZGNxaXRmYWlwdXpscWt5dWVwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzI1NDA5MjksImV4cCI6MjA4ODExNjkyOX0.AWDmzJAtc84QrhBP1Wu_rZdXmJjbrzySfkwj_9Lq_CI';

// Load Supabase JS from CDN
let supabase = null;

// ─── State ──────────────────────────────────────────────────
let selectedPriority = 'normal';
let notifications = [];

// ─── DOM Elements ───────────────────────────────────────────
const form = document.getElementById('notificationForm');
const titleInput = document.getElementById('notifTitle');
const bodyInput = document.getElementById('notifBody');
const targetRoleSelect = document.getElementById('targetRole');
const submitBtn = document.getElementById('submitBtn');
const historyList = document.getElementById('historyList');
const connectionStatus = document.getElementById('connectionStatus');
const toastContainer = document.getElementById('toastContainer');
const titleCount = document.getElementById('titleCount');
const bodyCount = document.getElementById('bodyCount');
const refreshBtn = document.getElementById('refreshBtn');

// ─── Initialize ─────────────────────────────────────────────
async function init() {
    // Load Supabase JS SDK dynamically
    await loadSupabaseSDK();

    // Init Supabase client
    supabase = window.supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);

    // Update connection status
    updateConnectionStatus('connected');

    // Set up event listeners
    setupEventListeners();

    // Load existing notifications
    await loadNotifications();

    // Subscribe to realtime changes
    subscribeToRealtime();
}

function loadSupabaseSDK() {
    return new Promise((resolve, reject) => {
        if (window.supabase) {
            resolve();
            return;
        }
        const script = document.createElement('script');
        script.src = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/dist/umd/supabase.min.js';
        script.onload = resolve;
        script.onerror = () => {
            updateConnectionStatus('error');
            reject(new Error('Failed to load Supabase SDK'));
        };
        document.head.appendChild(script);
    });
}

// ─── Connection Status ──────────────────────────────────────
function updateConnectionStatus(status) {
    const badge = connectionStatus;
    badge.className = 'status-badge ' + status;
    const text = badge.querySelector('span:last-child');

    switch (status) {
        case 'connected':
            text.textContent = 'Connected';
            break;
        case 'error':
            text.textContent = 'Disconnected';
            break;
        default:
            text.textContent = 'Connecting...';
    }
}

// ─── Event Listeners ────────────────────────────────────────
function setupEventListeners() {
    // Form submit
    form.addEventListener('submit', handleSubmit);

    // Character counters
    titleInput.addEventListener('input', () => {
        titleCount.textContent = titleInput.value.length;
    });

    bodyInput.addEventListener('input', () => {
        bodyCount.textContent = bodyInput.value.length;
    });

    // Priority buttons
    document.querySelectorAll('.priority-btn').forEach(btn => {
        btn.addEventListener('click', () => {
            document.querySelectorAll('.priority-btn').forEach(b => b.classList.remove('active'));
            btn.classList.add('active');
            selectedPriority = btn.dataset.priority;
        });
    });

    // Template chips
    document.querySelectorAll('.template-chip').forEach(chip => {
        chip.addEventListener('click', () => {
            titleInput.value = chip.dataset.title;
            bodyInput.value = chip.dataset.body;
            titleCount.textContent = titleInput.value.length;
            bodyCount.textContent = bodyInput.value.length;

            // Set priority
            const p = chip.dataset.priority;
            document.querySelectorAll('.priority-btn').forEach(b => b.classList.remove('active'));
            document.querySelector(`.priority-btn[data-priority="${p}"]`).classList.add('active');
            selectedPriority = p;

            // Visual feedback
            chip.style.transform = 'scale(0.95)';
            setTimeout(() => chip.style.transform = '', 150);
        });
    });

    // Refresh button
    refreshBtn.addEventListener('click', loadNotifications);
}

// ─── Send Notification ──────────────────────────────────────
async function handleSubmit(e) {
    e.preventDefault();

    const title = titleInput.value.trim();
    const body = bodyInput.value.trim();
    const targetRole = targetRoleSelect.value || null;

    if (!title || !body) {
        showToast('Please fill in both title and message', 'error');
        return;
    }

    // Set loading state
    submitBtn.classList.add('loading');

    try {
        const { data, error } = await supabase
            .from('push_notifications')
            .insert({
                title: title,
                body: body,
                priority: selectedPriority,
                target_role: targetRole,
                sent_by: 'admin_panel',
            })
            .select()
            .single();

        if (error) throw error;

        // Success!
        submitBtn.classList.remove('loading');
        submitBtn.classList.add('success');
        setTimeout(() => submitBtn.classList.remove('success'), 2000);

        showToast(`Notification sent: "${title}"`, 'success');

        // Reset form
        form.reset();
        titleCount.textContent = '0';
        bodyCount.textContent = '0';
        selectedPriority = 'normal';
        document.querySelectorAll('.priority-btn').forEach(b => b.classList.remove('active'));
        document.querySelector('.priority-btn[data-priority="normal"]').classList.add('active');

    } catch (error) {
        console.error('Error sending notification:', error);
        submitBtn.classList.remove('loading');
        showToast(`Failed to send: ${error.message}`, 'error');
    }
}

// ─── Load Notifications History ─────────────────────────────
async function loadNotifications() {
    try {
        // Spinning animation on refresh button
        refreshBtn.style.animation = 'spin 0.5s linear';
        setTimeout(() => refreshBtn.style.animation = '', 500);

        const { data, error } = await supabase
            .from('push_notifications')
            .select('*')
            .order('created_at', { ascending: false })
            .limit(50);

        if (error) throw error;

        notifications = data || [];
        renderNotifications();
        updateStats();

    } catch (error) {
        console.error('Error loading notifications:', error);
        // Show empty state if table doesn't exist yet
        historyList.innerHTML = `
            <div class="empty-state">
                <svg width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1" opacity="0.3">
                    <path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/>
                    <line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>
                </svg>
                <p>Table not found</p>
                <span>Create the 'push_notifications' table in Supabase first. See the setup guide.</span>
            </div>
        `;
    }
}

// ─── Render Notification History ────────────────────────────
function renderNotifications() {
    if (notifications.length === 0) {
        historyList.innerHTML = `
            <div class="empty-state">
                <svg width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1" opacity="0.3">
                    <path d="M22 17H2a3 3 0 0 0 3-3V9a7 7 0 0 1 14 0v5a3 3 0 0 0 3 3z"/>
                    <path d="M13.73 21a2 2 0 0 1-3.46 0"/>
                </svg>
                <p>No notifications sent yet</p>
                <span>Send your first notification using the form</span>
            </div>
        `;
        return;
    }

    historyList.innerHTML = notifications.map(n => {
        const time = formatTime(n.created_at);
        const roleTag = n.target_role
            ? `<span class="role-tag">${n.target_role}</span>`
            : `<span class="role-tag">All Staff</span>`;

        return `
            <div class="history-item">
                <div class="history-item-header">
                    <span class="history-priority-badge ${n.priority}">${n.priority}</span>
                    <span class="history-item-title">${escapeHtml(n.title)}</span>
                    <span class="history-item-time">${time}</span>
                </div>
                <div class="history-item-body">${escapeHtml(n.body)}</div>
                <div class="history-item-meta">
                    ${roleTag}
                    <span>By: ${escapeHtml(n.sent_by || 'system')}</span>
                </div>
            </div>
        `;
    }).join('');
}

// ─── Realtime Subscription ──────────────────────────────────
function subscribeToRealtime() {
    const channel = supabase
        .channel('admin_notifications_realtime')
        .on(
            'postgres_changes',
            { event: 'INSERT', schema: 'public', table: 'push_notifications' },
            (payload) => {
                console.log('🔔 New notification detected:', payload.new);
                // Add to beginning of list
                notifications.unshift(payload.new);
                renderNotifications();
                updateStats();
            }
        )
        .subscribe((status) => {
            console.log('Realtime status:', status);
            if (status === 'SUBSCRIBED') {
                updateConnectionStatus('connected');
            }
        });
}

// ─── Update Stats ───────────────────────────────────────────
function updateStats() {
    const total = notifications.length;
    const critical = notifications.filter(n => n.priority === 'critical').length;
    const high = notifications.filter(n => n.priority === 'high').length;

    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const todayCount = notifications.filter(n => new Date(n.created_at) >= today).length;

    // Animate number changes
    animateNumber('statTotal', total);
    animateNumber('statCritical', critical);
    animateNumber('statHigh', high);
    animateNumber('statToday', todayCount);
}

function animateNumber(elemId, targetNum) {
    const elem = document.getElementById(elemId);
    const currentNum = parseInt(elem.textContent) || 0;
    if (currentNum === targetNum) return;

    const duration = 500;
    const startTime = performance.now();

    function update(currentTime) {
        const elapsed = currentTime - startTime;
        const progress = Math.min(elapsed / duration, 1);
        const eased = 1 - Math.pow(1 - progress, 3); // easeOutCubic
        const current = Math.round(currentNum + (targetNum - currentNum) * eased);
        elem.textContent = current;
        if (progress < 1) requestAnimationFrame(update);
    }

    requestAnimationFrame(update);
}

// ─── Toast Notification ─────────────────────────────────────
function showToast(message, type = 'success') {
    const toast = document.createElement('div');
    toast.className = `toast ${type}`;
    toast.innerHTML = `
        <div class="toast-icon">${type === 'success' ? '✓' : '✕'}</div>
        <span>${escapeHtml(message)}</span>
    `;
    toastContainer.appendChild(toast);

    // Auto remove
    setTimeout(() => {
        toast.style.animation = 'toastFade 0.3s ease-out forwards';
        setTimeout(() => toast.remove(), 300);
    }, 4000);
}

// ─── Utilities ──────────────────────────────────────────────
function formatTime(dateStr) {
    const date = new Date(dateStr);
    const now = new Date();
    const diffMs = now - date;
    const diffMins = Math.floor(diffMs / 60000);
    const diffHours = Math.floor(diffMs / 3600000);
    const diffDays = Math.floor(diffMs / 86400000);

    if (diffMins < 1) return 'Just now';
    if (diffMins < 60) return `${diffMins}m ago`;
    if (diffHours < 24) return `${diffHours}h ago`;
    if (diffDays < 7) return `${diffDays}d ago`;

    return date.toLocaleDateString('en-IN', {
        day: 'numeric',
        month: 'short',
        hour: '2-digit',
        minute: '2-digit',
    });
}

function escapeHtml(text) {
    if (!text) return '';
    const div = document.createElement('div');
    div.textContent = text;
    return div.innerHTML;
}

// ─── Start ──────────────────────────────────────────────────
document.addEventListener('DOMContentLoaded', init);
