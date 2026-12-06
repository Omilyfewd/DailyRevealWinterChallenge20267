-- Daily Challenge database schema
--
-- This file is PostgreSQL-compatible and can be applied to either the local
-- test database or the Supabase SQL editor. Apply it only once.
--
-- PostgreSQL 15+ / Supabase PostgreSQL

BEGIN;

-- gen_random_uuid() is built into PostgreSQL 13+ and is also available on
-- Supabase, so no extra extension is required.

-- People participating in daily challenges. Discord IDs are optional so the
-- schema can also be used by a future website or moderation tool.
CREATE TABLE public.participants (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    display_name text NOT NULL
        CHECK (char_length(display_name) BETWEEN 1 AND 80),
    discord_user_id text UNIQUE,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

-- One row per daily challenge. challenge_date is the idempotency key used by
-- scheduled jobs, so a daily workflow can safely upsert the same date.
CREATE TABLE public.daily_challenges (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    challenge_date date NOT NULL UNIQUE,
    title text NOT NULL
        CHECK (char_length(title) BETWEEN 1 AND 200),
    description text NOT NULL DEFAULT ''
        CHECK (char_length(description) <= 10000),
    image_path text,
    audio_path text,
    link_url text,
    link_text text,
    discord_thread_id text UNIQUE,
    status text NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'published', 'archived')),
    source text NOT NULL DEFAULT 'manual'
        CHECK (source IN ('manual', 'days_json', 'workflow')),
    metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
    published_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

-- A participant can have one current submission per challenge. The unique
-- constraint also gives the scheduled workflow a safe upsert target.
CREATE TABLE public.challenge_submissions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    challenge_id uuid NOT NULL
        REFERENCES public.daily_challenges(id) ON DELETE CASCADE,
    participant_id uuid NOT NULL
        REFERENCES public.participants(id) ON DELETE CASCADE,
    content text NOT NULL DEFAULT ''
        CHECK (char_length(content) <= 20000),
    media_url text,
    status text NOT NULL DEFAULT 'submitted'
        CHECK (status IN ('submitted', 'withdrawn')),
    submitted_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT challenge_submissions_one_per_participant
        UNIQUE (challenge_id, participant_id),
    CONSTRAINT challenge_submissions_require_content
        CHECK (char_length(content) > 0 OR media_url IS NOT NULL)
);

-- Reactions can later be synchronized with Discord. The composite primary
-- key prevents the same participant from adding the same reaction twice.
CREATE TABLE public.submission_reactions (
    submission_id uuid NOT NULL
        REFERENCES public.challenge_submissions(id) ON DELETE CASCADE,
    participant_id uuid NOT NULL
        REFERENCES public.participants(id) ON DELETE CASCADE,
    reaction varchar(32) NOT NULL
        CHECK (char_length(reaction) BETWEEN 1 AND 32),
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (submission_id, participant_id, reaction)
);

CREATE INDEX daily_challenges_published_date_idx
    ON public.daily_challenges (challenge_date DESC)
    WHERE status = 'published';

CREATE INDEX daily_challenges_status_idx
    ON public.daily_challenges (status);

CREATE INDEX challenge_submissions_challenge_idx
    ON public.challenge_submissions (challenge_id, submitted_at DESC);

CREATE INDEX challenge_submissions_participant_idx
    ON public.challenge_submissions (participant_id, submitted_at DESC);

-- Keep updated_at columns accurate without requiring application code to
-- remember to set them.
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
    -- clock_timestamp() changes within a transaction, unlike now(), which
    -- keeps the transaction start time. This also makes trigger behavior
    -- straightforward to test in a single rollback-only transaction.
    NEW.updated_at = clock_timestamp();
    RETURN NEW;
END;
$$;

CREATE TRIGGER participants_set_updated_at
    BEFORE UPDATE ON public.participants
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER daily_challenges_set_updated_at
    BEFORE UPDATE ON public.daily_challenges
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER challenge_submissions_set_updated_at
    BEFORE UPDATE ON public.challenge_submissions
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Row Level Security is enabled by default. The database owner, Supabase
-- service_role, and a direct PostgreSQL connection used by GitHub Actions can
-- still write all rows. Public clients may only read published challenges.
ALTER TABLE public.participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.daily_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.challenge_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.submission_reactions ENABLE ROW LEVEL SECURITY;

CREATE POLICY published_challenges_are_publicly_readable
    ON public.daily_challenges
    FOR SELECT
    TO PUBLIC
    USING (status = 'published');

COMMENT ON TABLE public.daily_challenges IS
    'Daily challenge content and the corresponding Discord forum thread.';
COMMENT ON TABLE public.challenge_submissions IS
    'Participant text or media submissions for each daily challenge.';
COMMENT ON TABLE public.submission_reactions IS
    'Participant reactions to challenge submissions.';

COMMIT;
