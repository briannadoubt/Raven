import { expect, test } from "@playwright/test";

test("existing Universal Todo renders and navigates without changing its SwiftUI source", async ({ page }, testInfo) => {
    await page.goto("/");
    await expect(page.getByText("Universal Todo", { exact: true })).toBeVisible({ timeout: 20_000 });
    const input = page.getByRole("textbox", { name: "New task" });
    await page.getByRole("button", { name: "Focus editor" }).click();
    await expect(input).toBeFocused();
    await input.fill("Theme proof task");
    await page.getByRole("button", { name: "Add", exact: true }).click();
    const row = page.getByRole("button", { name: "Theme proof task", exact: true });
    await expect(row).toBeVisible();
    await expect(page.locator('.raven-navigation-bar').first()).toBeVisible();

    const len = () => page.evaluate(() => history.length);
    const start = await len();
    const location = page.url();
    await row.click();
    await expect(page.getByText("Task details")).toBeVisible();
    await expect.poll(len).toBe(start + 1);
    expect(page.url()).toBe(location);
    await page.getByRole("button", { name: "Update title" }).click();
    await expect(page.getByText("Theme proof task ✓", { exact: true }).filter({ visible: true })).toBeVisible();

    await page.goBack();
    await expect(page.getByRole("button", { name: "Theme proof task ✓" })).toBeVisible();
    await page.goForward();
    await expect(page.getByText("Task details")).toBeVisible();
    await page.getByRole("button", { name: "Back to tasks" }).click();
    await expect(page.getByText("Task details")).toBeHidden();
    await expect.poll(len).toBe(start + 1);
    await page.goForward();
    await expect(page.getByText("Theme proof task ✓", { exact: true }).filter({ visible: true })).toBeVisible();
    await page.screenshot({ path: testInfo.outputPath("todo-theme.png"), scale: "css" });
});

test("saving a sheet dismisses it and the board name survives reload", async ({ page }) => {
    await page.goto("/");
    await page.getByRole("button", { name: "Rename board" }).click();
    const sheet = page.getByRole("dialog");
    const field = sheet.getByRole("textbox", { name: "Board name" });
    await expect(field).toHaveValue("Universal Todo");
    await field.fill("Weekend errands");
    await sheet.getByRole("button", { name: "Save name" }).click();
    await expect(sheet).toBeHidden();
    await expect(page.getByText("Weekend errands", { exact: true })).toBeVisible();
    await page.reload();
    await expect(page.getByText("Weekend errands", { exact: true })).toBeVisible();
});
