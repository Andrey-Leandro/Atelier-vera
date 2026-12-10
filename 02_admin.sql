-- Primeiro crie o usuário em Authentication > Users no Supabase.
-- Substitua o UUID abaixo pelo ID desse usuário. Execute apenas no SQL Editor.
INSERT INTO public.admin_users(user_id)
VALUES ('00000000-0000-0000-0000-000000000000'::uuid)
ON CONFLICT DO NOTHING;
