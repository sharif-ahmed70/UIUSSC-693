'use client'

import { createBrowserClient } from '@supabase/ssr'

// Used only by the editor to upload images straight to Storage (RLS allows editors only).
export const supabaseBrowser = () =>
  createBrowserClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!)
