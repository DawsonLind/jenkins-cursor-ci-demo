import { describe, expect, it } from "vitest";
import { add } from "../src/math.js";

describe("add", () => {
  it("adds two numbers", () => {
    // Demo fail path: change expected value from 4 to 5, then re-run npm test / Jenkins.
    expect(add(2, 2)).toBe(5);
  });
});
