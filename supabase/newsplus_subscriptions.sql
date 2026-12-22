-- NEWS + — abonnements payés avec le solde interne TESTE (USD).
-- IMPORTANT : le portefeuille TESTE est un solde interne de l'application, pas un service bancaire ni de l'argent liquide.
-- À exécuter une seule fois dans Supabase > SQL Editor du projet TESTE partagé.
begin;

create table if not exists public.newsplus_subscriptions (
  user_id uuid primary key references auth.users(id) on delete cascade,
  plan text not null default 'FREE' check (plan in ('FREE','PREMIUM','PREMIUM_PLUS')),
  status text not null default 'active' check (status in ('active','expired')),
  started_at timestamptz,
  expires_at timestamptz,
  updated_at timestamptz not null default now(),
  check ((plan='FREE') or (started_at is not null and expires_at is not null))
);

create table if not exists public.newsplus_subscription_payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  plan text not null check (plan in ('PREMIUM','PREMIUM_PLUS')),
  amount_minor bigint not null check (amount_minor in (190,250)),
  currency text not null default 'USD' check (currency='USD'),
  idempotency_key uuid not null,
  created_at timestamptz not null default now(),
  unique(user_id,idempotency_key)
);

alter table public.newsplus_subscriptions enable row level security;
alter table public.newsplus_subscription_payments enable row level security;

drop policy if exists newsplus_subscription_own_read on public.newsplus_subscriptions;
create policy newsplus_subscription_own_read
  on public.newsplus_subscriptions for select to authenticated
  using (user_id=auth.uid());

drop policy if exists newsplus_payment_own_read on public.newsplus_subscription_payments;
create policy newsplus_payment_own_read
  on public.newsplus_subscription_payments for select to authenticated
  using (user_id=auth.uid());

revoke all on public.newsplus_subscriptions,public.newsplus_subscription_payments from public,anon,authenticated;
grant select on public.newsplus_subscriptions,public.newsplus_subscription_payments to authenticated;

create or replace function public.newsplus_purchase_subscription(
  p_plan text,
  p_idempotency_key uuid
) returns jsonb
language plpgsql
security definer
set search_path=public,auth,pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_amount bigint;
  v_balance bigint;
  v_existing public.newsplus_subscription_payments%rowtype;
  v_expires timestamptz;
begin
  if v_user is null then raise exception 'Connectez-vous avec votre compte TESTE.'; end if;
  if p_plan is null or p_plan not in ('PREMIUM','PREMIUM_PLUS') then raise exception 'Formule invalide.'; end if;
  if p_idempotency_key is null then raise exception 'Référence de paiement manquante.'; end if;
  v_amount := case p_plan when 'PREMIUM' then 190 else 250 end;

  -- Rejouer une demande déjà traitée sans débiter deux fois.
  select * into v_existing
  from public.newsplus_subscription_payments
  where user_id=v_user and idempotency_key=p_idempotency_key;
  if found then
    select expires_at into v_expires from public.newsplus_subscriptions where user_id=v_user;
    return jsonb_build_object('success',true,'plan',v_existing.plan,'amount_minor',v_existing.amount_minor,'expires_at',v_expires,'replayed',true);
  end if;

  -- Verrouiller le portefeuille USD avant de lire et modifier le solde.
  select balance_minor into v_balance
  from public.teste_wallets
  where user_id=v_user and currency='USD'
  for update;
  if not found then raise exception 'Portefeuille USD TESTE introuvable.'; end if;
  if coalesce(v_balance,0) < v_amount then
    raise exception 'Solde TESTE insuffisant. Il faut $ %.', to_char(v_amount::numeric/100,'FM990D00');
  end if;

  update public.teste_wallets
  set balance_minor=balance_minor-v_amount,updated_at=now()
  where user_id=v_user and currency='USD';

  insert into public.newsplus_subscription_payments(user_id,plan,amount_minor,idempotency_key)
  values(v_user,p_plan,v_amount,p_idempotency_key);

  if exists (
    select 1 from public.newsplus_subscriptions
    where user_id=v_user and plan=p_plan and status='active' and expires_at>now()
  ) then
    update public.newsplus_subscriptions
    set expires_at=expires_at+interval '30 days',updated_at=now()
    where user_id=v_user
    returning expires_at into v_expires;
  else
    v_expires := now()+interval '30 days';
    insert into public.newsplus_subscriptions(user_id,plan,status,started_at,expires_at,updated_at)
    values(v_user,p_plan,'active',now(),v_expires,now())
    on conflict(user_id) do update
      set plan=excluded.plan,status='active',started_at=excluded.started_at,
          expires_at=excluded.expires_at,updated_at=now()
    returning expires_at into v_expires;
  end if;

  return jsonb_build_object('success',true,'plan',p_plan,'amount_minor',v_amount,'expires_at',v_expires,'replayed',false);
end;
$$;

revoke all on function public.newsplus_purchase_subscription(text,uuid) from public,anon;
grant execute on function public.newsplus_purchase_subscription(text,uuid) to authenticated;

commit;
