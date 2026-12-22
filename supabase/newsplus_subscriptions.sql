-- NEWS + — abonnements et versement au compte spécial TESTE.
-- Le portefeuille TESTE est un solde interne à l'application, pas un compte bancaire.
-- À exécuter dans Supabase > SQL Editor du projet TESTE partagé.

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
  recipient_id uuid references auth.users(id),
  plan text not null check (plan in ('PREMIUM','PREMIUM_PLUS')),
  amount_minor bigint not null check (amount_minor in (190,250)),
  currency text not null default 'USD' check (currency='USD'),
  idempotency_key uuid not null,
  created_at timestamptz not null default now(),
  unique(user_id,idempotency_key)
);

-- Compatibilité si la première version de la migration a déjà été installée.
alter table public.newsplus_subscription_payments
  add column if not exists recipient_id uuid references auth.users(id);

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
  v_recipient uuid;
  v_recipient_account text;
  v_recipient_name text;
  v_sender_account text;
  v_sender_name text;
  v_amount bigint;
  v_balance bigint;
  v_existing public.newsplus_subscription_payments%rowtype;
  v_expires timestamptz;
  v_transfer uuid;
begin
  if v_user is null then raise exception 'Connectez-vous avec votre compte TESTE.'; end if;
  if p_plan is null or p_plan not in ('PREMIUM','PREMIUM_PLUS') then raise exception 'Formule invalide.'; end if;
  if p_idempotency_key is null then raise exception 'Référence de paiement manquante.'; end if;
  v_amount := case p_plan when 'PREMIUM' then 190 else 250 end;

  -- Rejouer une demande déjà traitée sans débiter ni créditer une seconde fois.
  select * into v_existing
  from public.newsplus_subscription_payments
  where user_id=v_user and idempotency_key=p_idempotency_key;
  if found then
    select expires_at into v_expires from public.newsplus_subscriptions where user_id=v_user;
    return jsonb_build_object(
      'success',true,'plan',v_existing.plan,'amount_minor',v_existing.amount_minor,
      'expires_at',v_expires,'replayed',true
    );
  end if;

  -- Identifier précisément le compte spécial par son adresse e-mail TESTE.
  select u.id,p.account_id,p.full_name
    into v_recipient,v_recipient_account,v_recipient_name
  from auth.users u
  left join public.teste_profiles p on p.user_id=u.id
  where lower(trim(u.email))=lower('news@dalzonshule.com')
  limit 1;

  if v_recipient is null then
    raise exception 'Le compte destinataire news@dalzonshule.com est introuvable dans TESTE.';
  end if;
  if v_recipient=v_user then
    raise exception 'Le compte NEWS + ne peut pas acheter son propre abonnement.';
  end if;
  if v_recipient_account is null then
    raise exception 'Le profil TESTE du compte NEWS + est incomplet.';
  end if;

  select account_id,full_name into v_sender_account,v_sender_name
  from public.teste_profiles where user_id=v_user;
  if v_sender_account is null then raise exception 'Votre profil TESTE est introuvable.'; end if;

  -- Créer uniquement le portefeuille destinataire manquant, sans toucher à un solde existant.
  insert into public.teste_wallets(user_id,currency,balance_minor)
  values(v_recipient,'USD',0)
  on conflict(user_id,currency) do nothing;

  -- Verrouiller les deux portefeuilles dans un ordre déterministe pour éviter les interblocages.
  perform 1
  from public.teste_wallets
  where (user_id=v_user and currency='USD')
     or (user_id=v_recipient and currency='USD')
  order by user_id
  for update;

  select balance_minor into v_balance
  from public.teste_wallets
  where user_id=v_user and currency='USD';
  if not found then raise exception 'Votre portefeuille USD TESTE est introuvable.'; end if;
  if coalesce(v_balance,0)<v_amount then
    raise exception 'Solde TESTE insuffisant. Il faut $ %.',to_char(v_amount::numeric/100,'FM990D00');
  end if;

  -- Débit client et crédit NEWS + dans la même transaction SQL.
  update public.teste_wallets
  set balance_minor=balance_minor-v_amount,updated_at=now()
  where user_id=v_user and currency='USD';

  update public.teste_wallets
  set balance_minor=balance_minor+v_amount,updated_at=now()
  where user_id=v_recipient and currency='USD';

  insert into public.newsplus_subscription_payments(user_id,recipient_id,plan,amount_minor,idempotency_key)
  values(v_user,v_recipient,p_plan,v_amount,p_idempotency_key);

  -- Journaliser également le transfert dans l'historique interne TESTE.
  insert into public.teste_transfers(
    sender_id,recipient_id,sender_currency,recipient_currency,
    sender_amount_minor,recipient_amount_minor,rate,
    sender_account,recipient_account,sender_name,recipient_name,idempotency_key
  ) values (
    v_user,v_recipient,'USD','USD',v_amount,v_amount,1,
    v_sender_account,v_recipient_account,v_sender_name,coalesce(v_recipient_name,'NEWS +'),p_idempotency_key
  ) returning id into v_transfer;

  insert into public.teste_notifications(user_id,title,body)
  values
    (v_user,'Abonnement NEWS + payé','Votre paiement NEWS + a été transféré au compte officiel NEWS +.'),
    (v_recipient,'Paiement NEWS + reçu','Un paiement d’abonnement NEWS + de $ '||to_char(v_amount::numeric/100,'FM990D00')||' a été reçu.');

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

  return jsonb_build_object(
    'success',true,'plan',p_plan,'amount_minor',v_amount,
    'expires_at',v_expires,'replayed',false,'transfer_id',v_transfer
  );
end;
$$;

revoke all on function public.newsplus_purchase_subscription(text,uuid) from public,anon;
grant execute on function public.newsplus_purchase_subscription(text,uuid) to authenticated;

commit;
