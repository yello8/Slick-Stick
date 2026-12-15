
-- SLICK STICK
-- Initial PostgreSQL Database Schema
-- Migration: 0001

create extension if not exists pgcrypto;

-- 1. PLAYER AND USER PROFILES

create table public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    username text unique,
    display_name text not null,
    avatar_url text,
    phone text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- 2. PHYSICAL VENUES

create table public.venues (
    id uuid primary key default gen_random_uuid(),
    name text not null,
    address text,
    city text,
    state text,
    postal_code text,
    country text default 'US',
    phone text,
    created_by uuid not null references public.profiles(id),
    created_at timestamptz not null default now()
);

-- 3. VENUE STAFF AND DIRECTORS

create table public.venue_memberships (
    id uuid primary key default gen_random_uuid(),
    venue_id uuid not null references public.venues(id) on delete cascade,
    profile_id uuid not null references public.profiles(id) on delete cascade,
    role text not null default 'director'
        check (role in ('owner', 'director', 'staff')),
    created_at timestamptz not null default now(),
    unique (venue_id, profile_id)
);

-- 4. TOURNAMENTS

create table public.tournaments (
    id uuid primary key default gen_random_uuid(),
    venue_id uuid not null references public.venues(id),
    created_by uuid not null references public.profiles(id),
    name text not null,
    description text,

    format text not null
        check (format in ('singles', 'teams')),

    ruleset text not null default 'standard',

    status text not null default 'draft'
        check (status in (
            'draft',
            'open',
            'registration_closed',
            'in_progress',
            'completed',
            'cancelled'
        )),

    team_size_min integer not null default 1,
    team_size_max integer not null default 1,

    max_entries integer,

    entry_fee_cents integer not null default 0,
    platform_fee_cents integer not null default 0,
    currency text not null default 'USD',

    registration_opens_at timestamptz,
    registration_closes_at timestamptz,
    starts_at timestamptz,

    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),

    check (team_size_min >= 1),
    check (team_size_max >= team_size_min),
    check (entry_fee_cents >= 0),
    check (platform_fee_cents >= 0),
    check (format != 'singles' or
        (team_size_min = 1 and team_size_max = 1))
);

-- 5. TEAMS

create table public.teams (
    id uuid primary key default gen_random_uuid(),
    tournament_id uuid not null references public.tournaments(id) on delete cascade,
    name text not null,
    captain_id uuid references public.profiles(id),
    created_at timestamptz not null default now(),
    unique (id, tournament_id),
    unique (tournament_id, name)
);

-- 6. TEAM MEMBERS

create table public.team_members (
    id uuid primary key default gen_random_uuid(),
    team_id uuid not null references public.teams(id) on delete cascade,
    profile_id uuid not null references public.profiles(id),
    joined_at timestamptz not null default now(),
    unique (team_id, profile_id)
);

-- 7. TOURNAMENT REGISTRATIONS

create table public.tournament_entries (
    id uuid primary key default gen_random_uuid(),
    tournament_id uuid not null references public.tournaments(id) on delete cascade,
    player_id uuid references public.profiles(id),
    team_id uuid references public.teams(id),
    status text not null default 'pending'
        check (status in (
            'pending',
            'confirmed',
            'waitlisted',
            'withdrawn'
        )),
    seed integer,
    registered_at timestamptz not null default now(),

    check (
        (player_id is not null and team_id is null)
        or
        (player_id is null and team_id is not null)
    )
);

create unique index unique_player_entry
on public.tournament_entries(tournament_id, player_id)
where player_id is not null;

create unique index unique_team_entry
on public.tournament_entries(tournament_id, team_id)
where team_id is not null;

-- 8. MATCHES

create table public.matches (
    id uuid primary key default gen_random_uuid(),
    tournament_id uuid not null references public.tournaments(id) on delete cascade,
    round_number integer not null,
    match_number integer not null,
    status text not null default 'scheduled'
        check (status in (
            'scheduled',
            'ready',
            'in_progress',
            'completed',
            'forfeit'
        )),
    scheduled_at timestamptz,
    started_at timestamptz,
    completed_at timestamptz,
    winner_entry_id uuid references public.tournament_entries(id),
    next_match_id uuid references public.matches(id),
    created_at timestamptz not null default now(),

    check (round_number >= 1),
    check (match_number >= 1),
    unique (tournament_id, round_number, match_number)
);

-- 9. MATCH PARTICIPANTS AND SCORES

create table public.match_participants (
    id uuid primary key default gen_random_uuid(),
    match_id uuid not null references public.matches(id) on delete cascade,
    entry_id uuid not null references public.tournament_entries(id),
    slot integer not null check (slot in (1, 2)),
    score integer not null default 0,
    unique (match_id, entry_id),
    unique (match_id, slot)
);

-- 10. PAYMENTS

create table public.payments (
    id uuid primary key default gen_random_uuid(),
    entry_id uuid not null references public.tournament_entries(id),
    payer_id uuid not null references public.profiles(id),

    amount_cents integer not null,
    platform_fee_cents integer not null default 0,
    currency text not null default 'USD',

    provider text not null default 'stripe',
    provider_payment_id text unique,

    status text not null default 'pending'
        check (status in (
            'pending',
            'processing',
            'paid',
            'failed',
            'refunded',
            'partially_refunded'
        )),

    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),

    check (amount_cents >= 0),
    check (platform_fee_cents >= 0)
);

-- 11. PERFORMANCE INDEXES

create index idx_tournaments_venue
on public.tournaments(venue_id);

create index idx_tournaments_status
on public.tournaments(status);

create index idx_tournaments_start
on public.tournaments(starts_at);

create index idx_entries_tournament
on public.tournament_entries(tournament_id);

create index idx_matches_tournament
on public.matches(tournament_id);

create index idx_match_participants_match
on public.match_participants(match_id);

create index idx_team_members_profile
on public.team_members(profile_id);

create index idx_payments_entry
on public.payments(entry_id);

-- END INITIAL SCHEMA
