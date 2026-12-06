-- Self-test for the daily challenge schema.
-- Run against a database that already has database/schema.sql and seed.sql.
-- The test uses a transaction and rolls all test records back.

\set ON_ERROR_STOP on

BEGIN;

DO $test$
DECLARE
    test_participant_id uuid;
    test_challenge_id uuid;
    test_submission_id uuid;
    old_updated_at timestamptz;
    new_updated_at timestamptz;
BEGIN
    IF to_regclass('public.daily_challenges') IS NULL THEN
        RAISE EXCEPTION 'Schema test failed: public.daily_challenges does not exist';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.daily_challenges LIMIT 1) THEN
        RAISE EXCEPTION 'Schema test failed: seed data has no daily challenges';
    END IF;

    INSERT INTO public.participants (display_name, discord_user_id)
    VALUES ('Schema Test Participant', 'schema-test-participant')
    RETURNING id INTO test_participant_id;

    INSERT INTO public.daily_challenges (
        challenge_date,
        title,
        description,
        status,
        source
    )
    VALUES (
        DATE '2099-12-31',
        'Schema Test Challenge',
        'Temporary row used by the database self-test.',
        'draft',
        'manual'
    )
    RETURNING id INTO test_challenge_id;

    -- challenge_date must remain unique.
    BEGIN
        INSERT INTO public.daily_challenges (challenge_date, title)
        VALUES (DATE '2099-12-31', 'Duplicate Date Challenge');
        RAISE EXCEPTION 'Schema test failed: duplicate challenge_date was accepted';
    EXCEPTION
        WHEN unique_violation THEN NULL;
    END;

    -- The updated_at trigger must modify the timestamp.
    SELECT updated_at INTO old_updated_at
    FROM public.daily_challenges
    WHERE id = test_challenge_id;

    UPDATE public.daily_challenges
    SET title = 'Updated Schema Test Challenge'
    WHERE id = test_challenge_id;

    SELECT updated_at INTO new_updated_at
    FROM public.daily_challenges
    WHERE id = test_challenge_id;

    IF new_updated_at <= old_updated_at THEN
        RAISE EXCEPTION 'Schema test failed: updated_at trigger did not update timestamp';
    END IF;

    INSERT INTO public.challenge_submissions (
        challenge_id,
        participant_id,
        content
    )
    VALUES (
        test_challenge_id,
        test_participant_id,
        'Temporary schema test submission.'
    )
    RETURNING id INTO test_submission_id;

    -- A submission must include text or a media URL.
    BEGIN
        INSERT INTO public.challenge_submissions (
            challenge_id,
            participant_id,
            content
        )
        VALUES (
            test_challenge_id,
            test_participant_id,
            ''
        );
        RAISE EXCEPTION 'Schema test failed: empty submission was accepted';
    EXCEPTION
        WHEN check_violation THEN NULL;
    END;

    -- A participant cannot submit twice to the same challenge.
    BEGIN
        INSERT INTO public.challenge_submissions (
            challenge_id,
            participant_id,
            content
        )
        VALUES (
            test_challenge_id,
            test_participant_id,
            'Duplicate submission.'
        );
        RAISE EXCEPTION 'Schema test failed: duplicate submission was accepted';
    EXCEPTION
        WHEN unique_violation THEN NULL;
    END;

    INSERT INTO public.submission_reactions (
        submission_id,
        participant_id,
        reaction
    )
    VALUES (
        test_submission_id,
        test_participant_id,
        'test'
    );

    -- The same reaction cannot be inserted twice.
    BEGIN
        INSERT INTO public.submission_reactions (
            submission_id,
            participant_id,
            reaction
        )
        VALUES (
            test_submission_id,
            test_participant_id,
            'test'
        );
        RAISE EXCEPTION 'Schema test failed: duplicate reaction was accepted';
    EXCEPTION
        WHEN unique_violation THEN NULL;
    END;
END;
$test$;

ROLLBACK;

\echo 'Database schema test passed.'
