-- ============================================================
-- SUPABASE DATABASE SETUP FOR PUSH NOTIFICATIONS
-- ============================================================

-- ═══════════════════════════════════════════════════════════
-- FCM TOKEN TABLE - Store user device tokens
-- ═══════════════════════════════════════════════════════════
-- DROP TABLE IF EXISTS user_fcm_tokens CASCADE;

CREATE TABLE user_fcm_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    fcm_token TEXT NOT NULL,
    device_info TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id)
);

ALTER TABLE user_fcm_tokens ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can update own token"
ON user_fcm_tokens FOR UPDATE
USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own token"
ON user_fcm_tokens FOR INSERT
WITH CHECK (auth.uid() = user_id);

-- ═══════════════════════════════════════════════════════════
-- NEARBY USERS RPC FUNCTION
-- ═══════════════════════════════════════════════════════════
-- DROP FUNCTION IF EXISTS get_nearby_user_tokens(DECIMAL, DECIMAL, INTEGER);

CREATE OR REPLACE FUNCTION get_nearby_user_tokens(
    lat DOUBLE PRECISION,
    lon DOUBLE PRECISION,
    radius INTEGER
)
RETURNS TABLE(user_id UUID, fcm_token TEXT)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        u.id,
        t.fcm_token
    FROM user_fcm_tokens t
    JOIN users u ON u.id = t.user_id
    WHERE u.current_location IS NOT NULL
    AND ST_DWithin(
        u.current_location::geography,
        ST_SetSRID(ST_MakePoint(lon, lat), 4326)::geography,
        radius
    );
END;
$$;

-- ═══════════════════════════════════════════════════════════
-- NEARBY CRIMES RPC FUNCTION  
-- ═══════════════════════════════════════════════════════════
-- DROP FUNCTION IF EXISTS nearby_crimes;

CREATE OR REPLACE FUNCTION nearby_crimes(
    lat DOUBLE PRECISION,
    lon DOUBLE PRECISION,
    radius INTEGER
)
RETURNS TABLE(
    id UUID,
    title TEXT,
    category TEXT,
    severity TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    distance_meters DOUBLE PRECISION
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        c.id,
        c.title,
        c.category,
        c.severity,
        c.latitude,
        c.longitude,
        ST_Distance(
            c.location::geography,
            ST_SetSRID(ST_MakePoint(lon, lat), 4326)::geography
        ) AS distance_meters
    FROM crime_data c
    WHERE c.status = 'approved'
    AND c.location IS NOT NULL
    AND ST_DWithin(
        c.location::geography,
        ST_SetSRID(ST_MakePoint(lon, lat), 4326)::geography,
        radius
    )
    ORDER BY distance_meters ASC;
END;
$$;