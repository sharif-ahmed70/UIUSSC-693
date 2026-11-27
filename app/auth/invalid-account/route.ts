import { NextRequest, NextResponse } from 'next/server'
import { createServerSupabaseClient } from '@/lib/supabase/server'

export async function GET(request: NextRequest){
  const supabase = await createServerSupabaseClient()
  await supabase.auth.signOut()

  const destination = new URL('/login', request.url)
  destination.searchParams.set('message', 'official-email-required')
  return NextResponse.redirect(destination)
}
