export function formatEventDate(date: string){
  return new Intl.DateTimeFormat('en-GB', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'UTC'
  }).format(new Date(`${date}T00:00:00Z`))
}

export function formatDisplayDate(date: string){
  return new Intl.DateTimeFormat('en-GB', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'Asia/Dhaka'
  }).format(new Date(date))
}

export function formatDisplayDateTime(date: string){
  return new Intl.DateTimeFormat('en-GB', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
    timeZone: 'Asia/Dhaka',
  }).format(new Date(date))
}

export function parseDhakaLocalDateTime(value: string){
  return new Date(`${value}${value.length === 16 ? ':00' : ''}+06:00`)
}

export function toDhakaIsoDateTime(value: string){
  return parseDhakaLocalDateTime(value).toISOString()
}
