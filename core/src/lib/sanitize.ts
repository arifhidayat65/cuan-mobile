/**
 * Strip HTML tags from free-text input (defense-in-depth against stored XSS).
 * React escapes text on render, but stripping at the service layer ensures no
 * raw HTML is ever persisted, regardless of the consumer.
 */
export function stripHtmlTags(input: string): string {
  return input.replace(/<[^>]*>/g, '');
}
