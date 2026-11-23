// How the report's sentences are put together.

export const capital = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);

// A sentence ends with one full stop, even after an amount that ends with
// its own ("… на 143,7 тыс.").
export const sentence = (text: string) => (text.endsWith(".") ? text : `${text}.`);
