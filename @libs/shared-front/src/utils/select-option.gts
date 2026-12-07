import Component from '@glimmer/component';
import type { ComponentLike } from '@glint/template';

// @lat: [[frontend/shared-front#Plomberie power-select partagée]]
// Cross-cutting power-select plumbing shared by every front lib whose selects
// persist a stable code while displaying a translated / localized label. The
// option VALUES and their label keys are domain and stay in each lib; only the
// mechanics live here.

// Option shape consumed by TpkSelect / TpkSelectPrefab: `value` is the stored
// code, `label` the displayed text. The custom `toString` is REQUIRED because
// power-select renders each option via `String(option)` — without it the
// dropdown shows "[object Object]". Always build options with
// `labelledOption()` rather than an object literal.
export interface LabelledOption {
  value: string;
  label: string;
  toString(): string;
}

export function labelledOption(value: string, label: string): LabelledOption {
  return { value, label, toString: () => label };
}

// power-select hands back `unknown`: depending on when in the cycle it is read,
// either the stored code string or (before our onChange normalises it) the
// option object itself.
export function codeOf(selected: unknown): string {
  if (typeof selected === 'string') {
    return selected;
  }
  if (selected && typeof selected === 'object' && 'value' in selected) {
    return String(selected.value);
  }
  return '';
}

// Exported on purpose: consumers expose public properties typed
// `ComponentLike<SelectedItemSignature>`; unexported, ember-tsc cannot name it
// in their declarations and the build fails with TS4029.
export interface SelectedItemSignature {
  Args: {
    selected: unknown;
    extra?: unknown;
  };
  Blocks: { default: [] };
  Element: HTMLElement;
}

// Trigger (`@selectedItemComponent`) for a select whose changeset stores only
// the code: TpkValidationSelect binds `@selected` to that code, so without this
// the trigger shows `in_progress` / a raw UUID instead of the label. The
// options list is passed BY REFERENCE (a thunk) so the trigger always resolves
// against the current list rather than a snapshot.
//
// A code absent from the list (historical value outside the enum, referential
// not loaded yet) falls back to the code itself rather than an empty trigger.
//
// The explicit `ComponentLike<…>` return type is REQUIRED: ember-tsc's
// declaration build cannot name the anonymous class type inferred from a bare
// class expression (TS2883/TS4041 — internal Glint types leak into the inferred
// signature). `lint:types` (--noEmit) does not catch it; only `pnpm build` /
// `pnpm dev` (build:watch) does.
export function selectedOptionComponent(
  getOptions: () => LabelledOption[]
): ComponentLike<SelectedItemSignature> {
  return class extends Component<SelectedItemSignature> {
    get label(): string {
      const code = codeOf(this.args.selected);
      if (!code) {
        return '';
      }
      return getOptions().find((o) => o.value === code)?.label ?? code;
    }

    <template>
      <span ...attributes>{{this.label}}{{yield}}</span>
    </template>
  };
}
