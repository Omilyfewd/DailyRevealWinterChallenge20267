-- WARNING: This schema is for context only and is not meant to be run.
-- Table order and constraints may not be valid for execution.

CREATE TABLE public.participants (
  discord_user_id text NOT NULL,
  username text NOT NULL,
  avatar_hash text,
  opted_in boolean NOT NULL DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  last_seen_at timestamp with time zone NOT NULL DEFAULT now(),
  full_name text,
  email text UNIQUE,
  phone_number text,
  CONSTRAINT participants_pkey PRIMARY KEY (discord_user_id)
);
CREATE TABLE public.challenge_threads (
  challenge_date date NOT NULL,
  forum_channel_id text NOT NULL,
  thread_id text NOT NULL UNIQUE,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT challenge_threads_pkey PRIMARY KEY (challenge_date)
);
CREATE TABLE public.thread_messages (
  message_id text NOT NULL,
  challenge_date date NOT NULL,
  thread_id text NOT NULL,
  sender_id text NOT NULL,
  sender_username text,
  mentioned_user_ids ARRAY NOT NULL DEFAULT '{}'::text[],
  content text,
  has_attachment boolean NOT NULL DEFAULT false,
  posted_at timestamp with time zone NOT NULL,
  scraped_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT thread_messages_pkey PRIMARY KEY (message_id),
  CONSTRAINT thread_messages_challenge_date_fkey FOREIGN KEY (challenge_date) REFERENCES public.challenge_threads(challenge_date)
);
CREATE TABLE public.pairings (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  user_a_id text NOT NULL,
  user_b_id text NOT NULL,
  active boolean NOT NULL DEFAULT true,
  matched_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT pairings_pkey PRIMARY KEY (id),
  CONSTRAINT pairings_user_a_id_fkey FOREIGN KEY (user_a_id) REFERENCES public.participants(discord_user_id),
  CONSTRAINT pairings_user_b_id_fkey FOREIGN KEY (user_b_id) REFERENCES public.participants(discord_user_id)
);
CREATE TABLE public.daily_credits (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  challenge_date date NOT NULL,
  discord_user_id text NOT NULL,
  credited_via_poster_id text NOT NULL,
  source_message_id text NOT NULL,
  credited_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT daily_credits_pkey PRIMARY KEY (id),
  CONSTRAINT daily_credits_challenge_date_fkey FOREIGN KEY (challenge_date) REFERENCES public.challenge_threads(challenge_date),
  CONSTRAINT daily_credits_discord_user_id_fkey FOREIGN KEY (discord_user_id) REFERENCES public.participants(discord_user_id),
  CONSTRAINT daily_credits_credited_via_poster_id_fkey FOREIGN KEY (credited_via_poster_id) REFERENCES public.participants(discord_user_id),
  CONSTRAINT daily_credits_source_message_id_fkey FOREIGN KEY (source_message_id) REFERENCES public.thread_messages(message_id)
);
