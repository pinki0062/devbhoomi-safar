import { supabase } from './supabase';

async function requireUser() {
  const { data, error } = await supabase.auth.getUser();
  if (error) throw error;
  if (!data.user) throw new Error('पहले मोबाइल OTP से लॉगिन करें।');
  return data.user;
}

export async function listSupportThreads({ admin = false } = {}) {
  await requireUser();
  let query = supabase.from('support_threads').select('*').order('last_message_at', { ascending: false });
  if (!admin) query = query.eq('user_id', (await requireUser()).id);
  const { data, error } = await query;
  if (error) throw error;
  return data || [];
}

export async function createSupportThread(subject = 'General Support') {
  const user = await requireUser();
  const [{ data: driver }, { data: hotel }] = await Promise.all([
    supabase.from('driver_profiles').select('user_id').eq('user_id', user.id).maybeSingle(),
    supabase.from('hotels').select('id').eq('owner_id', user.id).limit(1).maybeSingle()
  ]);
  const user_role = driver ? 'driver' : hotel ? 'hotel' : 'customer';
  const { data, error } = await supabase.from('support_threads')
    .insert({ user_id: user.id, user_role, subject: String(subject || 'General Support').trim().slice(0, 120) })
    .select('*').single();
  if (error) throw error;
  return data;
}

export async function listSupportMessages(threadId) {
  await requireUser();
  const { data, error } = await supabase.from('support_messages').select('*')
    .eq('thread_id', threadId).order('created_at', { ascending: true });
  if (error) throw error;
  return data || [];
}

export async function sendSupportMessage(threadId, body, { admin = false } = {}) {
  const user = await requireUser();
  const message = String(body || '').trim();
  if (!message) throw new Error('कृपया संदेश लिखें।');
  if (message.length > 5000) throw new Error('संदेश 5000 अक्षरों से छोटा रखें।');
  const [{ data: driver }, { data: hotel }] = admin ? [{ data: null }, { data: null }] : await Promise.all([
    supabase.from('driver_profiles').select('user_id').eq('user_id', user.id).maybeSingle(),
    supabase.from('hotels').select('id').eq('owner_id', user.id).limit(1).maybeSingle()
  ]);
  const sender_role = admin ? 'admin' : driver ? 'driver' : hotel ? 'hotel' : 'customer';
  const { data, error } = await supabase.from('support_messages')
    .insert({ thread_id: threadId, sender_id: user.id, sender_role, body: message })
    .select('*').single();
  if (error) throw error;
  return data;
}

export async function setSupportThreadStatus(threadId, status) {
  await requireUser();
  if (!['pending', 'in_progress', 'resolved'].includes(status)) throw new Error('अमान्य स्थिति।');
  const { data, error } = await supabase.from('support_threads').update({ status })
    .eq('id', threadId).select('*').single();
  if (error) throw error;
  return data;
}

export function subscribeSupportThread(threadId, onChange) {
  return supabase.channel(`support-thread-${threadId}`)
    .on('postgres_changes', { event: '*', schema: 'public', table: 'support_messages', filter: `thread_id=eq.${threadId}` }, onChange)
    .subscribe();
}

export function subscribeSupportInbox(onChange) {
  return supabase.channel('support-inbox-live')
    .on('postgres_changes', { event: '*', schema: 'public', table: 'support_threads' }, onChange)
    .subscribe();
}
