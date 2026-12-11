import directory from "../data/airlines.json" with { type: "json" };

/** An airline the app lists. Shared with the app, which bundles data/airlines.json. */
export interface Airline {
  /** IATA code, such as "DL". */
  code: string;
  name: string;
  /** The airline's own site. Web search and fetch are limited to it. */
  domain: string;
  /** Its baggage page, when already known. */
  policyUrl?: string;
}

export const airlines: Airline[] = directory;

export function airlineByCode(code: string): Airline | undefined {
  return airlines.find((airline) => airline.code === code.toUpperCase());
}
