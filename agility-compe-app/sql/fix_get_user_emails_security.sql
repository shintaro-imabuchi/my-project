-- get_user_emails() のセキュリティ修正（2027-01-01）
--
-- 問題: SECURITY DEFINER で auth.users を読む関数だが、GRANT/REVOKE が無く
--       既定で PUBLIC 実行可だったため、anon キーだけで登録者全員の氏名・
--       メールアドレスが取得できた（2026-11-19 点検で発見、2027-01-01 再確認）。
--
-- 修正:
--   1. 呼び出し者がサイトオーナー（public.is_site_owner()）の場合だけ行を返す
--      （オーナー以外の authenticated ユーザー＝参加登録アプリの一般会員にも見せない）
--   2. search_path を固定（SECURITY DEFINER 関数の定石）
--   3. PUBLIC / anon から実行権限を剥奪し、authenticated のみに付与
--
-- app_admin.py は管理者ログイン直後に sign_in_as_owner() でオーナーとして
-- サインインしてから呼んでいるため、アプリ側の変更は不要。
--
-- Supabase ダッシュボードの SQL Editor でこのファイル全体を実行する。

CREATE OR REPLACE FUNCTION public.get_user_emails()
RETURNS TABLE (
    user_name  text,
    email      text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        (u.raw_user_meta_data->>'name')::text AS user_name,
        u.email::text
    FROM auth.users AS u
    WHERE public.is_site_owner()
    ORDER BY 1;
$$;

REVOKE ALL ON FUNCTION public.get_user_emails() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_user_emails() TO authenticated;
