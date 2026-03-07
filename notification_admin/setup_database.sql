-- ============================================================
-- ICU Push Notifications Table
-- Run this SQL in your Supabase SQL Editor (Dashboard > SQL Editor)
-- ============================================================

-- 1. Create the push_notifications table
CREATE TABLE IF NOT EXISTS push_notifications (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    priority TEXT DEFAULT 'normal' CHECK (priority IN ('low', 'normal', 'high', 'critical')),
    target_role TEXT,  -- NULL means all roles, or 'Doctor', 'Nurse', 'Ward Boy'
    sent_by TEXT DEFAULT 'system',
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Enable Row Level Security (RLS)
ALTER TABLE push_notifications ENABLE ROW LEVEL SECURITY;

-- 3. Allow anyone (authenticated or anon) to INSERT notifications
--    This lets the web admin panel (using anon key) send notifications
CREATE POLICY "Allow insert for all" ON push_notifications
    FOR INSERT
    WITH CHECK (true);

-- 4. Allow anyone to SELECT notifications (needed for realtime & history)
CREATE POLICY "Allow read for all" ON push_notifications
    FOR SELECT
    USING (true);

-- 5. Enable Realtime on this table (CRITICAL for push notifications to work!)
--    This makes Supabase broadcast changes to all subscribed clients
ALTER PUBLICATION supabase_realtime ADD TABLE push_notifications;

-- 6. Create an index for faster queries by date
CREATE INDEX IF NOT EXISTS idx_push_notifications_created_at 
    ON push_notifications(created_at DESC);

-- 7. Create an index for filtering by target_role
CREATE INDEX IF NOT EXISTS idx_push_notifications_target_role 
    ON push_notifications(target_role);

-- ============================================================
-- DONE! After running this:
-- 1. Open the web admin panel (notification_admin/index.html)
-- 2. Send a notification
-- 3. It will pop up on the Flutter app running on the phone!
-- ============================================================
