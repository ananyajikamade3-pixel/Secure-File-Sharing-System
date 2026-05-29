-- =========================================================================
-- 🔐 VAULTDROP SUPABASE SCHEMA (REQUIRED)
-- =========================================================================
-- 1. Go to your Supabase Dashboard -> SQL Editor
-- 2. Click "New Query"
-- 3. Paste this ENTIRE script and click "RUN"
-- 4. This creates the 'users' and 'files' tables and handles ID generation.
-- =========================================================================

-- 1. Tables
-- =============================================
CREATE TABLE IF NOT EXISTS public.users (
  id         uuid REFERENCES auth.users NOT NULL PRIMARY KEY,
  email      text,
  name       text,
  username   text UNIQUE,
  share_id   text UNIQUE,
  ecc_public_key text,
  ecc_private_enc text,
  ecc_private_iv text,
  ecc_private_salt text,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.users ADD COLUMN IF NOT EXISTS name     text;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS share_id text UNIQUE;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS ecc_public_key text;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS ecc_private_enc text;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS ecc_private_iv text;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS ecc_private_salt text;

CREATE TABLE IF NOT EXISTS public.files (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  file_name   text NOT NULL,
  file_path   text NOT NULL,
  iv          text NOT NULL,
  salt        text,
  sha256      text,
  key_wrap    text,
  status      text NOT NULL CHECK (status IN ('stored', 'shared')),
  share_state text NOT NULL DEFAULT 'none' CHECK (share_state IN ('none', 'pending', 'accepted', 'declined')),
  receiver_action_at timestamptz,
  size        bigint,
  user_id     uuid REFERENCES public.users(id) ON DELETE CASCADE,
  sender_id   uuid REFERENCES public.users(id) ON DELETE SET NULL,
  receiver_id uuid REFERENCES public.users(id) ON DELETE SET NULL,
  created_at  timestamptz DEFAULT now()
);

ALTER TABLE public.files ADD COLUMN IF NOT EXISTS salt   text;
ALTER TABLE public.files ADD COLUMN IF NOT EXISTS sha256 text;
ALTER TABLE public.files ADD COLUMN IF NOT EXISTS key_wrap text;
ALTER TABLE public.files ADD COLUMN IF NOT EXISTS share_state text NOT NULL DEFAULT 'none';
ALTER TABLE public.files ADD COLUMN IF NOT EXISTS receiver_action_at timestamptz;
ALTER TABLE public.files ADD COLUMN IF NOT EXISTS sender_id uuid REFERENCES public.users(id) ON DELETE SET NULL;
ALTER TABLE public.files ADD COLUMN IF NOT EXISTS receiver_id uuid REFERENCES public.users(id) ON DELETE SET NULL;

-- 2. Trigger: Auto-create user profile on signup
-- =============================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger AS $$
BEGIN
  INSERT INTO public.users (id, email, name, username, share_id, created_at)
  VALUES (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'name', ''),
    coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1)),
    coalesce(new.raw_user_meta_data->>'share_id', upper(substr(md5(random()::text), 1, 8))),
    now()
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- 3. Row Level Security (RLS) for Tables
-- =============================================
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.files ENABLE ROW LEVEL SECURITY;

-- Drop old policies
DROP POLICY IF EXISTS "Public can lookup users"             ON public.users;
DROP POLICY IF EXISTS "User inserts own profile"            ON public.users;
DROP POLICY IF EXISTS "User updates own profile"            ON public.users;
DROP POLICY IF EXISTS "File owners and participants can read" ON public.files;
DROP POLICY IF EXISTS "Authenticated users can create files" ON public.files;
DROP POLICY IF EXISTS "Sender or receiver can update share state" ON public.files;
DROP POLICY IF EXISTS "Owner can delete own files"          ON public.files;

-- Create fresh policies
CREATE POLICY "Public can lookup users" 
  ON public.users FOR SELECT USING (true);

CREATE POLICY "User inserts own profile" 
  ON public.users FOR INSERT WITH CHECK (auth.uid() = id);

CREATE POLICY "User updates own profile"
  ON public.users FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

CREATE POLICY "File owners and participants can read" 
  ON public.files FOR SELECT
  USING (auth.uid() = user_id OR auth.uid() = sender_id OR auth.uid() = receiver_id);

CREATE POLICY "Authenticated users can create files" 
  ON public.files FOR INSERT
  WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Sender or receiver can update share state"
  ON public.files FOR UPDATE
  USING (auth.uid() = sender_id OR auth.uid() = receiver_id)
  WITH CHECK (auth.uid() = sender_id OR auth.uid() = receiver_id);

CREATE POLICY "Owner can delete own files" 
  ON public.files FOR DELETE
  USING (auth.uid() = user_id OR auth.uid() = sender_id);

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.users TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.files TO anon, authenticated;

-- =============================================
-- SUCCESS MESSAGE
-- =============================================
NOTIFY pgrst, 'reload schema';

SELECT '✅ VaultDrop Schema v2.2 applied successfully! Schema cache has been reloaded. 
Now go to Storage → uploads bucket → Policies and add the 3 storage policies manually.' as status;