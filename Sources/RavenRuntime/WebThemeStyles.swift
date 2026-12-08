/// Raven's default web design tokens and component styles.
enum WebThemeStyles {
    static let stylesheet = """
        :root {
            --system-primary: #000000;
            --system-secondary: #3c3c43;
            --system-tertiary: #48484a;
            --system-accent: #007AFF;
            --system-background: #ffffff;
            --system-secondary-background: #f2f2f7;
            --system-tertiary-background: #ffffff;
            --system-grouped-background: #f2f2f7;
            --system-label: #000000;
            --system-secondary-label: #3c3c43;
            --system-tertiary-label: #48484a;
            --system-separator: #c6c6c8;
            --system-fill: rgba(120, 120, 128, 0.2);
            --system-secondary-fill: rgba(120, 120, 128, 0.16);
            --system-control-background: #ffffff;
            --system-control-border: #c6c6c8;
            color-scheme: light dark;
            --raven-surface: var(--system-background);
            --raven-surface-grouped: var(--system-grouped-background);
            --raven-surface-raised: var(--system-tertiary-background);
            --raven-surface-control: var(--system-fill);
            --raven-foreground: var(--system-label);
            --raven-foreground-muted: var(--system-secondary-label);
            --raven-border: var(--system-separator);
            --raven-border-subtle: var(--system-secondary-fill);
            --raven-accent: var(--system-accent);
            --raven-focus-ring: var(--raven-accent);
            --raven-space-2: 8px;
            --raven-space-3: 12px;
            --raven-space-4: 16px;
            --raven-space-6: 28px;
            --raven-radius-control: 8px;
            --raven-radius-group: 20px;
            --raven-radius-shell: 24px;
            --raven-radius-pill: 999px;
            --raven-type-body: 1rem;
            --raven-type-title: 1.125rem;
            --raven-type-large-title: 1.875rem;
            --raven-control-min-size: 44px;
        }
        @media (prefers-color-scheme: dark) {
            :root {
                --system-primary: #ffffff;
                --system-secondary: #ebebf5;
                --system-tertiary: #ebebf5;
                --system-accent: #0A84FF;
                --system-background: #000000;
                --system-secondary-background: #1c1c1e;
                --system-tertiary-background: #2c2c2e;
                --system-grouped-background: #1c1c1e;
                --system-label: #ffffff;
                --system-secondary-label: rgba(235, 235, 245, 0.6);
                --system-tertiary-label: rgba(235, 235, 245, 0.3);
                --system-separator: #38383a;
                --system-fill: rgba(120, 120, 128, 0.36);
                --system-secondary-fill: rgba(120, 120, 128, 0.32);
                --system-control-background: #1c1c1e;
                --system-control-border: #38383a;
            }
        }
        * { box-sizing: border-box; }
        body { margin: 0; padding: 0; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif; color: var(--raven-foreground); background-color: var(--raven-surface); }
        button { cursor: pointer; transition: all 0.15s; border: none; background: transparent; padding: 0; font: inherit; color: inherit; text-align: inherit; }
        button:hover { filter: brightness(0.95); }
        button:active { transform: translateY(1px); }
        .raven-progress-bar { width: 100%; height: 8px; border-radius: 4px; appearance: none; -webkit-appearance: none; -moz-appearance: none; }
        .raven-progress-bar::-webkit-progress-bar { background-color: var(--system-fill); border-radius: 4px; }
        .raven-progress-bar::-webkit-progress-value { background-color: var(--system-accent); border-radius: 4px; transition: width 0.3s ease; }
        .raven-progress-bar::-moz-progress-bar { background-color: var(--system-accent); border-radius: 4px; transition: width 0.3s ease; }
        .raven-progress-container { display: flex; flex-direction: column; gap: 8px; align-items: flex-start; }
        @keyframes raven-spinner-rotate { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }
        input[type="range"] { -webkit-appearance: none; appearance: none; width: 100%; height: 20px; background: transparent; border-radius: 3px; outline: none; }
        input[type="range"]::-webkit-slider-runnable-track { height: 6px; background: var(--system-fill); border-radius: 3px; }
        input[type="range"]::-webkit-slider-thumb { -webkit-appearance: none; appearance: none; width: 20px; height: 20px; margin-top: -7px; border-radius: 50%; background: var(--system-accent); cursor: pointer; border: 2px solid var(--system-control-background); box-shadow: 0 2px 6px rgba(0,0,0,0.2); }
        input[type="range"]::-moz-range-track { height: 6px; background: var(--system-fill); border-radius: 3px; }
        input[type="range"]::-moz-range-thumb { width: 20px; height: 20px; border-radius: 50%; background: var(--system-accent); cursor: pointer; border: 2px solid var(--system-control-background); box-shadow: 0 2px 6px rgba(0,0,0,0.2); }

        :where(button, a, input, select, textarea, [tabindex]):focus-visible {
            outline: 2px solid var(--raven-focus-ring);
            outline-offset: 2px;
        }

        @media (prefers-reduced-motion: reduce) {
            button { transition: none; }
        }

        /* Automatic forms share one style regardless of presentation. */
        :where(.raven-form-automatic) {
            --raven-section-padding: 0;
            --raven-section-border: none;
            --raven-section-rows-display: flex;
            padding: var(--raven-space-3) var(--raven-space-4) var(--raven-space-6);
            background: var(--raven-surface-grouped);
            min-block-size: 100%;
            color: var(--raven-foreground);
        }

        :where(.raven-form-automatic) .raven-section-legend {
            padding: 0 var(--raven-space-4) var(--raven-space-2);
        }

        :where(.raven-form-automatic) .raven-section-rows {
            flex-direction: column;
            padding-inline: var(--raven-space-4);
            min-inline-size: 0;
            background: var(--raven-surface-raised);
            border-radius: var(--raven-radius-group);
        }

        :where(.raven-form-automatic) .raven-section-rows > * {
            min-inline-size: 0;
            min-block-size: var(--raven-control-min-size);
            align-content: center;
        }

        :where(.raven-form-automatic) .raven-section-rows > * + * {
            box-shadow: 0 -1px var(--raven-border-subtle);
        }

        :where(.raven-form-automatic) :is(.raven-section-rows, .raven-picker) {
            --raven-field-border: none;
            --raven-field-background: transparent;
            --raven-field-radius: 0px;
            --raven-field-font-size: var(--raven-type-body);
        }

        :where(.raven-form-automatic) .raven-section-rows {
            --raven-field-padding: var(--raven-space-2) 0;
        }

        :where(.raven-form-automatic) .raven-section-rows textarea {
            display: block;
        }

        :where(.raven-form-automatic) .raven-picker {
            justify-content: space-between;
        }

        :where(.raven-form-automatic) .raven-picker > select {
            max-inline-size: 62%;
        }

        :where(.raven-form-automatic) label:has(> input[role="switch"]) {
            flex-direction: row-reverse;
            justify-content: space-between;
        }

        :where(.raven-form-automatic) input[role="switch"] {
            appearance: none;
            flex: none;
            inline-size: 46px;
            block-size: 26px;
            margin: 0;
            border-radius: var(--raven-radius-pill);
            background: var(--raven-surface-control);
            cursor: pointer;
        }

        :where(.raven-form-automatic) input[role="switch"]:checked {
            background: var(--raven-accent);
        }

        :where(.raven-form-automatic) input[role="switch"]::before {
            content: "";
            display: block;
            inline-size: 20px;
            block-size: 20px;
            margin: 3px;
            border-radius: 50%;
            background: white;
            box-shadow: 0 1px 4px #0003;
        }

        :where(.raven-form-automatic) input[role="switch"]:checked::before {
            margin-inline-start: 23px;
        }

        """
}
