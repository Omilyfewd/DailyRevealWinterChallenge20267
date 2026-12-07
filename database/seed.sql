-- Deterministic test data for the local PostgreSQL database.
-- Safe to run more than once.

BEGIN;

INSERT INTO public.participants (
    display_name,
    discord_user_id
)
VALUES
    ('Test Participant', '000000000000000001'),
    ('Second Test Participant', '000000000000000002')
ON CONFLICT (discord_user_id) DO UPDATE
SET display_name = EXCLUDED.display_name;

INSERT INTO public.daily_challenges (
    challenge_date,
    title,
    description,
    image_path,
    link_url,
    link_text,
    status,
    source,
    published_at
)
VALUES
    (
        DATE '2026-12-02',
        'Welcome to the Pursuit Calendar',
        'This is your first day. Come back tomorrow to reveal what lies behind the next door.',
        'filler.png',
        'https://www.example.com/',
        'Open the calendar',
        'published',
        'days_json',
        TIMESTAMPTZ '2026-12-02 08:00:00+00'
    ),
    (
        DATE '2026-12-03',
        'A Cozy Glow',
        'Tomorrow''s surprise is warming up nicely. Keep the date in mind and check back after sunset.',
        'filler.png',
        NULL,
        NULL,
        'published',
        'days_json',
        TIMESTAMPTZ '2026-12-03 08:00:00+00'
    ),
    (
        DATE '2026-12-04',
        'Festive Lights',
        'A little sparkle is on its way. It''s the season of small surprises and bright ideas.',
        'filler1.png',
        'https://www.example.com/next',
        'See what''s next',
        'published',
        'days_json',
        TIMESTAMPTZ '2026-12-04 08:00:00+00'
    )
ON CONFLICT (challenge_date) DO UPDATE
SET
    title = EXCLUDED.title,
    description = EXCLUDED.description,
    image_path = EXCLUDED.image_path,
    link_url = EXCLUDED.link_url,
    link_text = EXCLUDED.link_text,
    status = EXCLUDED.status,
    source = EXCLUDED.source,
    published_at = EXCLUDED.published_at;

INSERT INTO public.challenge_submissions (
    challenge_id,
    participant_id,
    content,
    media_url,
    status
)
SELECT
    challenge.id,
    participant.id,
    'This is a seeded test submission.',
    'https://example.com/test-submission.mp4',
    'submitted'
FROM public.daily_challenges AS challenge
CROSS JOIN public.participants AS participant
WHERE challenge.challenge_date = DATE '2026-12-04'
  AND participant.discord_user_id = '000000000000000001'
ON CONFLICT (challenge_id, participant_id) DO UPDATE
SET
    content = EXCLUDED.content,
    media_url = EXCLUDED.media_url,
    status = EXCLUDED.status;

INSERT INTO public.submission_reactions (
    submission_id,
    participant_id,
    reaction
)
SELECT
    submission.id,
    participant.id,
    'celebrate'
FROM public.challenge_submissions AS submission
JOIN public.daily_challenges AS challenge
  ON challenge.id = submission.challenge_id
JOIN public.participants AS participant
  ON participant.discord_user_id = '000000000000000002'
WHERE challenge.challenge_date = DATE '2026-12-04'
ON CONFLICT DO NOTHING;

COMMIT;
