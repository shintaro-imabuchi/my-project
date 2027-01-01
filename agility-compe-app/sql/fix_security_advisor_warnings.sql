-- Security Advisor 警告への対応（2027-01-01）
--
-- 対応する警告（23件中10件）:
--   A. rls_policy_always_true         app_settings_write（anon含め誰でも書き換え可）
--   B. rls_policy_always_true         events_write（ログインした一般会員でも書き換え・削除可）
--   C. public_bucket_allows_listing   images バケット（anon含め誰でも一覧・アップロード・削除可）
--   D. function_search_path_mutable   7関数
--
-- 書き込みはすべて「オーナーとしてサインインした管理画面／スタッフ画面／MulmoClaudeの更新スクリプト」
-- からしか行っていないため、書き込み権限を public.is_site_owner() に限定してもアプリは動作する。
-- 公開サイト・参加登録アプリは SELECT と公開URL（画像）しか使わないため影響なし。
--
-- 対応しない警告（設計どおり）:
--   * anon/authenticated が SECURITY DEFINER 関数を実行できる:
--       get_entries_with_dogs / get_race_results / get_registration_summary（出走表・結果・申込状況の公開用）
--       get_seminar_availability / submit_seminar_application（セミナー申込フォーム用）
--       get_user_emails（2027-01-01にオーナー限定化済み）/ is_site_owner（判定用）
--   * Leaked Password Protection（Proプラン以上の機能。現在Freeプラン）
--
-- Supabase ダッシュボードの SQL Editor でこのファイル全体を実行する。

BEGIN;

-- ------------------------------------------------------------
-- A. app_settings: 書き込みをオーナーのみに（読み取り用の app_settings_select はそのまま）
-- ------------------------------------------------------------
DROP POLICY IF EXISTS "app_settings_write" ON public.app_settings;
DROP POLICY IF EXISTS "app_settings_owner_write" ON public.app_settings;
CREATE POLICY "app_settings_owner_write" ON public.app_settings
    FOR ALL TO authenticated
    USING (public.is_site_owner())
    WITH CHECK (public.is_site_owner());

-- ------------------------------------------------------------
-- B. events: 書き込みをオーナーのみに（読み取り用の events_select はそのまま）
-- ------------------------------------------------------------
DROP POLICY IF EXISTS "events_write" ON public.events;
DROP POLICY IF EXISTS "events_owner_write" ON public.events;
CREATE POLICY "events_owner_write" ON public.events
    FOR ALL TO authenticated
    USING (public.is_site_owner())
    WITH CHECK (public.is_site_owner());

-- ------------------------------------------------------------
-- C. Storage images バケット: 全権ポリシーを削除し、オーナーのみ操作可に
--    （バケット自体は public のままなので、トップ画像の公開URL表示には影響しない）
-- ------------------------------------------------------------
DROP POLICY IF EXISTS "Allow full access to images bucket" ON storage.objects;
DROP POLICY IF EXISTS "Allow full access to images bucket (authenticated)" ON storage.objects;
DROP POLICY IF EXISTS "images_owner_all" ON storage.objects;
CREATE POLICY "images_owner_all" ON storage.objects
    FOR ALL TO authenticated
    USING (bucket_id = 'images' AND public.is_site_owner())
    WITH CHECK (bucket_id = 'images' AND public.is_site_owner());

-- ------------------------------------------------------------
-- D. search_path の固定（関数本体は public のテーブルを修飾なしで参照しているため public を指定）
-- ------------------------------------------------------------
ALTER FUNCTION public.update_events_updated_at()        SET search_path = public;
ALTER FUNCTION public.update_race_configs_updated_at()  SET search_path = public;
ALTER FUNCTION public.update_race_results_updated_at()  SET search_path = public;
ALTER FUNCTION public.update_competitions_updated_at()  SET search_path = public;
ALTER FUNCTION public.update_entries_updated_at()       SET search_path = public;
ALTER FUNCTION public.get_race_results(bigint)          SET search_path = public;
ALTER FUNCTION public.get_entries_with_dogs(bigint)     SET search_path = public;

COMMIT;
