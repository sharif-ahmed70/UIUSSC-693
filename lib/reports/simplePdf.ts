export function createSimplePdf(title: string, lines: string[]): Buffer {
  const pages = chunk([title, '', ...lines], 48)
  const objects: string[] = []
  objects[1] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'

  const pageIds = pages.map((_, index) => 3 + index * 2)
  objects[2] = `<< /Type /Pages /Kids [${pageIds.map((id) => `${id} 0 R`).join(' ')}] /Count ${pages.length} >>`
  pages.forEach((pageLines, index) => {
    const pageId = pageIds[index]
    const contentId = pageId + 1
    const content = `BT /F1 10 Tf 50 790 Td 14 TL ${pageLines.map((line) => `(${escapePdf(line)}) Tj T*`).join(' ')} ET`
    objects[pageId] = `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 1 0 R >> >> /Contents ${contentId} 0 R >>`
    objects[contentId] = `<< /Length ${Buffer.byteLength(content, 'ascii')} >>\nstream\n${content}\nendstream`
  })

  const catalogId = objects.length
  objects[catalogId] = '<< /Type /Catalog /Pages 2 0 R >>'
  let pdf = '%PDF-1.4\n% UIUSSC report\n'
  const offsets = [0]
  for (let id = 1; id < objects.length; id += 1) {
    offsets[id] = Buffer.byteLength(pdf, 'ascii')
    pdf += `${id} 0 obj\n${objects[id]}\nendobj\n`
  }
  const xrefOffset = Buffer.byteLength(pdf, 'ascii')
  pdf += `xref\n0 ${objects.length}\n0000000000 65535 f \n`
  for (let id = 1; id < objects.length; id += 1) {
    pdf += `${String(offsets[id]).padStart(10, '0')} 00000 n \n`
  }
  pdf += `trailer\n<< /Size ${objects.length} /Root ${catalogId} 0 R >>\nstartxref\n${xrefOffset}\n%%EOF`
  return Buffer.from(pdf, 'ascii')
}

function escapePdf(value: string): string {
  return value.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)').replaceAll(/[^\x20-\x7E]/g, '-')
}

function chunk<T>(items: T[], size: number): T[][] {
  return Array.from({ length: Math.ceil(items.length / size) }, (_, index) => items.slice(index * size, (index + 1) * size))
}
