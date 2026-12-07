import Component from '@glimmer/component';
import { cached, tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { on } from '@ember/modifier';
import type { ComponentLike } from '@glint/template';
import TpkForm from '@triptyk/ember-input-validation/components/tpk-form';
import { service } from '@ember/service';
import type AccessRecordService from '#src/services/access-record.ts';
import type SourceSystemService from '#src/services/source-system.ts';
import type ReferentialsService from '#src/services/referentials.ts';
import type { AccessRecordChangeset } from '#src/changesets/access-record.ts';
import {
  createAccessRecordValidationSchema,
  type ValidatedAccessRecord,
} from '#src/components/forms/access-record-validation.ts';
import type RouterService from '@ember/routing/router-service';
import { create, fillable, clickable } from 'ember-cli-page-object';
import type FlashMessageService from 'ember-cli-flash/services/flash-messages';
import { t, type IntlService } from 'ember-intl';
import { LinkTo } from '@ember/routing';
import type ImmerChangeset from 'ember-immer-changeset';
import HandleSaveService from '@libs/shared-front/services/handle-save';
import ArrowLeftIcon from '@libs/shared-front/assets/icons/arrow-left';
import {
  labelledOption,
  selectedOptionComponent,
  type LabelledOption,
  type SelectedItemSignature,
} from '@libs/shared-front/utils/select-option';
import {
  ACCESS_TYPES,
  accessTypeLabelKey,
  type AccessType,
} from '#src/utils/access-record-options.ts';
import {
  localizedLabel,
  type BilingualReferential,
} from '#src/utils/referential-label.ts';
import type { Purpose } from '#src/schemas/purposes.ts';
import type { LegalBasis } from '#src/schemas/legal-bases.ts';
import type { DataCategory } from '#src/schemas/data-categories.ts';
import type { SourceSystem } from '#src/schemas/source-systems.ts';
import type { EligibleAccessor } from '#src/schemas/eligible-accessors.ts';

interface AccessRecordFormArgs {
  changeset: AccessRecordChangeset;
  validationSchema: ReturnType<typeof createAccessRecordValidationSchema>;
  purposes: Purpose[];
  legalBases: LegalBasis[];
  dataCategories: DataCategory[];
  sourceSystems: SourceSystem[];
  eligibleAccessors: EligibleAccessor[];
}

// @lat: [[frontend/access-record-options#Référentiels dynamiques vs enum statique]]
// Referential-backed selects (legalBasis, dataCategories, purpose, sourceSystem)
// use the shared power-select plumbing: `value` is the stable `code` returned by
// the backend referential, `label` its display text, resolved from the record's
// bilingual labels for the active locale — see [[frontend/access-record-options#Libellés bilingues résolus côté frontend]].

export default class AccessRecordForm extends Component<AccessRecordFormArgs> {
  @service declare accessRecord: AccessRecordService;
  @service('source-system') declare sourceSystem: SourceSystemService;
  @service declare referentials: ReferentialsService;
  @service declare router: RouterService;
  @service declare flashMessages: FlashMessageService;
  @service declare intl: IntlService;
  @service declare handleSave: HandleSaveService;

  // Systèmes sources ajoutés à la volée via l'affordance « + Ajouter », fusionnés
  // aux référentiels chargés depuis le backend (@sourceSystems).
  @tracked addedSourceSystems: LabelledOption[] = [];
  @tracked isAddingSourceSystem = false;
  @tracked newSourceSystemLabel = '';
  @tracked sourceSystemSaving = false;

  onSubmit = async (
    data: ValidatedAccessRecord,
    c: ImmerChangeset<ValidatedAccessRecord>
  ) => {
    await this.handleSave.handleSave({
      saveAction: () => this.accessRecord.create(data),
      changeset: c,
      successMessage: 'access-records.forms.accessRecord.messages.saveSuccess',
      transitionOnSuccess: 'dashboard.access-records',
    });
  };

  // @lat: [[frontend/forms#Stocker un Date, pas une string, pendant l'édition]]
  // Store the raw Date (not an ISO string): TpkDatepickerPrefab re-feeds this
  // value to tempus-dominus on every re-render, and a string forces it back
  // through DateTime.fromString (crash-prone, and always logs "TD: Using a
  // string for date options..."). access-record-validation.ts converts to
  // ISO for the actual submitted payload.
  setAccessedAt = (dates: Date[]) => {
    // Cast: DraftAccessRecord declares `string | null` (to satisfy TpkForm's
    // changeset<->schema type coupling), but the actual runtime value stored
    // here is a Date — see the @lat note above.
    this.args.changeset.set(
      'accessedAt',
      (dates[0] ?? null) as unknown as string | null
    );
  };

  // accessType — no backend referential exists for this field (unlike
  // purpose/legalBasis/dataCategories), so it stays a static frontend enum, but
  // its options are translated like the others: the changeset keeps the stable
  // code, the select displays the localised label.
  @cached
  get accessTypeOptions(): LabelledOption[] {
    return ACCESS_TYPES.map((value) =>
      labelledOption(value, this.intl.t(accessTypeLabelKey(value)))
    );
  }

  @cached
  get accessTypeSelectedItemComponent(): ComponentLike<SelectedItemSignature> {
    return selectedOptionComponent(() => this.accessTypeOptions);
  }

  setAccessType = (option: unknown) => {
    // Cast : les options sont construites depuis ACCESS_TYPES, donc la valeur
    // choisie appartient nécessairement à l'union attendue par le changeset.
    const value = (option as LabelledOption | null)?.value as
      | AccessType
      | undefined;
    this.args.changeset.set('accessType', value);
  };

  @cached
  get purposeOptions(): LabelledOption[] {
    return this.args.purposes.map((p) =>
      labelledOption(p.code, this.localized(p))
    );
  }

  // Libellé du référentiel dans la locale active (fallback français), recalculé
  // quand l'utilisateur change de langue puisque `intl.primaryLocale` est suivi.
  private localized(referential: BilingualReferential): string {
    return localizedLabel(referential, this.intl.primaryLocale);
  }

  @cached
  get purposeSelectedItemComponent(): ComponentLike<SelectedItemSignature> {
    return selectedOptionComponent(() => this.purposeOptions);
  }

  setPurpose = (option: unknown) => {
    const value = (option as LabelledOption | null)?.value;
    this.args.changeset.set('purpose', value);
  };

  @cached
  get legalBasisOptions(): LabelledOption[] {
    return this.args.legalBases.map((b) =>
      labelledOption(b.code, this.localized(b))
    );
  }

  @cached
  get legalBasisSelectedItemComponent(): ComponentLike<SelectedItemSignature> {
    return selectedOptionComponent(() => this.legalBasisOptions);
  }

  setLegalBasis = (option: unknown) => {
    const value = (option as LabelledOption | null)?.value;
    this.args.changeset.set('legalBasis', value);
  };

  @cached
  get dataCategoryOptions(): LabelledOption[] {
    return this.args.dataCategories.map((c) =>
      labelledOption(c.code, this.localized(c))
    );
  }

  @cached
  get dataCategorySelectedItemComponent(): ComponentLike<SelectedItemSignature> {
    return selectedOptionComponent(() => this.dataCategoryOptions);
  }

  // accessorRef — select des utilisateurs habilités à créer un record (chargés
  // depuis /eligible-accessors). Approche A : la valeur stockée EST le nom
  // affiché (snapshot), donc options string simples, comme accessType.
  get accessorOptions(): string[] {
    return this.args.eligibleAccessors.map((accessor) => accessor.name);
  }

  // sourceSystem — référentiel backend (comme purpose/legalBasis) MAIS creatable :
  // les systèmes ajoutés via « + Ajouter » sont fusionnés aux options chargées.
  get sourceSystemOptions(): LabelledOption[] {
    const fromBackend = this.args.sourceSystems.map((s) =>
      labelledOption(s.code, this.localized(s))
    );
    return [...fromBackend, ...this.addedSourceSystems];
  }

  @cached
  get sourceSystemSelectedItemComponent(): ComponentLike<SelectedItemSignature> {
    return selectedOptionComponent(() => this.sourceSystemOptions);
  }

  setSourceSystem = (option: unknown) => {
    const value = (option as LabelledOption | null)?.value;
    this.args.changeset.set('sourceSystem', value);
  };

  @action
  toggleAddSourceSystem() {
    this.isAddingSourceSystem = !this.isAddingSourceSystem;
    this.newSourceSystemLabel = '';
  }

  @action
  updateNewSourceSystemLabel(event: Event) {
    this.newSourceSystemLabel = (event.target as HTMLInputElement).value;
  }

  @action
  async addSourceSystem() {
    const label = this.newSourceSystemLabel.trim();
    if (!label || this.sourceSystemSaving) {
      return;
    }
    this.sourceSystemSaving = true;
    try {
      const created = await this.sourceSystem.create(label);
      // Éviter les doublons d'options si le backend a renvoyé un système déjà connu.
      const alreadyKnown = this.sourceSystemOptions.some(
        (o) => o.value === created.code
      );
      if (!alreadyKnown) {
        this.addedSourceSystems = [
          ...this.addedSourceSystems,
          labelledOption(created.code, created.label),
        ];
      }
      this.args.changeset.set('sourceSystem', created.code);
      // Le cache du service alimente le tableau et la vue détail : sans
      // invalidation, le nouveau système y resterait affiché sous son code.
      this.referentials.invalidate();
      this.isAddingSourceSystem = false;
      this.newSourceSystemLabel = '';
    } catch {
      this.flashMessages.danger(
        this.intl.t(
          'access-records.forms.accessRecord.messages.sourceSystemError'
        )
      );
    } finally {
      this.sourceSystemSaving = false;
    }
  }

  // dataCategories — multi-select. Stored as a CSV string of codes to match
  // the existing AccessRecordService contract (it splits the CSV into the
  // array the backend expects: dataCategories: array(string()).min(1)).
  //
  // @lat: [[frontend/access-record-options#Bug connu — TpkSelect en mode multiple]]
  // NOTE: @triptyk/ember-input@4.0.0-alpha.1 TpkSelect maps @multiple={{true}}
  // to power-select's @multiple={{undefined}} (its getter is
  // `multiple === true ? undefined : false`), so power-select runs in
  // single-select mode and fires onChange with the single chosen option rather
  // than the full array. We therefore accept BOTH shapes: a real array (future
  // fix) or a single option which we toggle into the existing CSV — giving a
  // working multi-pick experience today.
  setDataCategories = (selection: unknown) => {
    let codes: string[];
    if (Array.isArray(selection)) {
      codes = (selection as LabelledOption[]).map((o) => o.value);
    } else if (
      selection &&
      typeof selection === 'object' &&
      'value' in selection
    ) {
      const code = String((selection as LabelledOption).value);
      const current = (this.args.changeset.get('dataCategories') as string)
        ? (this.args.changeset.get('dataCategories') as string)
            .split(',')
            .map((s) => s.trim())
            .filter(Boolean)
        : [];
      codes = current.includes(code)
        ? current.filter((s) => s !== code)
        : [...current, code];
    } else {
      codes = [];
    }
    this.args.changeset.set('dataCategories', codes.join(','));
  };

  <template>
    <h1 class="text-2xl font-semibold mb-4" data-test-access-record-form-title>
      {{t "access-records.pages.create.title"}}
    </h1>
    <TpkForm
      @changeset={{@changeset}}
      @onSubmit={{this.onSubmit}}
      @validationSchema={{@validationSchema}}
      data-test-access-record-form
      as |F|
    >
      <div class="grid grid-cols-12 gap-x-6 gap-y-3 max-w-4xl">
        <F.TpkDatepickerPrefab
          @label={{t "access-records.forms.accessRecord.labels.accessedAt"}}
          @validationField="accessedAt"
          @onChange={{this.setAccessedAt}}
          @dateFormat="yyyy-MM-dd[T]HH:mm:ss[Z]"
          class="col-span-12 md:col-span-6"
        />
        <F.TpkSelectPrefab
          @label={{t "access-records.forms.accessRecord.labels.accessorRef"}}
          @validationField="accessorRef"
          @options={{this.accessorOptions}}
          @placeholder={{t
            "access-records.forms.accessRecord.placeholders.select"
          }}
          class="col-span-12 md:col-span-6"
        />
        <F.TpkInputPrefab
          @label={{t "access-records.forms.accessRecord.labels.dataSubjectRef"}}
          @validationField="dataSubjectRef"
          class="col-span-12 md:col-span-6"
        />
        <F.TpkSelectPrefab
          @label={{t "access-records.forms.accessRecord.labels.dataCategories"}}
          @validationField="dataCategories"
          @multiple={{true}}
          @options={{this.dataCategoryOptions}}
          @onChange={{this.setDataCategories}}
          @selectedItemComponent={{this.dataCategorySelectedItemComponent}}
          @placeholder={{t
            "access-records.forms.accessRecord.placeholders.select"
          }}
          class="col-span-12 md:col-span-6"
        />
        <F.TpkSelectPrefab
          @label={{t "access-records.forms.accessRecord.labels.accessType"}}
          @validationField="accessType"
          @options={{this.accessTypeOptions}}
          @onChange={{this.setAccessType}}
          @selectedItemComponent={{this.accessTypeSelectedItemComponent}}
          @placeholder={{t
            "access-records.forms.accessRecord.placeholders.select"
          }}
          class="col-span-12 md:col-span-6"
        />
        <F.TpkSelectPrefab
          @label={{t "access-records.forms.accessRecord.labels.purpose"}}
          @validationField="purpose"
          @options={{this.purposeOptions}}
          @onChange={{this.setPurpose}}
          @selectedItemComponent={{this.purposeSelectedItemComponent}}
          @placeholder={{t
            "access-records.forms.accessRecord.placeholders.select"
          }}
          class="col-span-12 md:col-span-6"
        />
        <F.TpkSelectPrefab
          @label={{t "access-records.forms.accessRecord.labels.legalBasis"}}
          @validationField="legalBasis"
          @options={{this.legalBasisOptions}}
          @onChange={{this.setLegalBasis}}
          @selectedItemComponent={{this.legalBasisSelectedItemComponent}}
          @placeholder={{t
            "access-records.forms.accessRecord.placeholders.select"
          }}
          class="col-span-12 md:col-span-6"
        />
        <div class="col-span-12 md:col-span-6">
          <F.TpkSelectPrefab
            @label={{t "access-records.forms.accessRecord.labels.sourceSystem"}}
            @validationField="sourceSystem"
            @options={{this.sourceSystemOptions}}
            @onChange={{this.setSourceSystem}}
            @selectedItemComponent={{this.sourceSystemSelectedItemComponent}}
            @placeholder={{t
              "access-records.forms.accessRecord.placeholders.select"
            }}
          />
          {{#if this.isAddingSourceSystem}}
            <div class="flex items-center gap-2 mt-2">
              <input
                type="text"
                class="input input-bordered input-sm flex-1"
                aria-label={{t
                  "access-records.forms.accessRecord.placeholders.newSourceSystem"
                }}
                placeholder={{t
                  "access-records.forms.accessRecord.placeholders.newSourceSystem"
                }}
                value={{this.newSourceSystemLabel}}
                {{on "input" this.updateNewSourceSystemLabel}}
                data-test-new-source-system-input
              />
              <button
                type="button"
                class="btn btn-sm btn-primary"
                disabled={{this.sourceSystemSaving}}
                {{on "click" this.addSourceSystem}}
                data-test-save-source-system
              >
                {{t
                  "access-records.forms.accessRecord.actions.saveSourceSystem"
                }}
              </button>
              <button
                type="button"
                class="btn btn-sm btn-ghost"
                {{on "click" this.toggleAddSourceSystem}}
              >
                {{t
                  "access-records.forms.accessRecord.actions.cancelSourceSystem"
                }}
              </button>
            </div>
          {{else}}
            <button
              type="button"
              class="btn btn-link btn-sm px-0 mt-1"
              {{on "click" this.toggleAddSourceSystem}}
              data-test-add-source-system
            >
              {{t "access-records.forms.accessRecord.actions.addSourceSystem"}}
            </button>
          {{/if}}
        </div>
        <F.TpkInputPrefab
          @label={{t "access-records.forms.accessRecord.labels.recipient"}}
          @validationField="recipient"
          class="col-span-12 md:col-span-6"
        />
        <F.TpkCheckboxPrefab
          @label={{t
            "access-records.forms.accessRecord.labels.isSpecialCategory"
          }}
          @validationField="isSpecialCategory"
          class="col-span-12 md:col-span-6"
        />
        <F.TpkTextareaPrefab
          @label={{t "access-records.forms.accessRecord.labels.justification"}}
          @validationField="justification"
          class="col-span-12"
        />
        <div class="col-span-12 flex items-center justify-between gap-2">
          <button type="submit" class="btn btn-primary">
            {{t "access-records.forms.accessRecord.actions.submit"}}
          </button>
          <LinkTo
            @route="dashboard.access-records"
            class="text-sm text-primary underline text-center mt-2 inline-flex items-center gap-1"
          >
            <ArrowLeftIcon class="size-4" />
            {{t "access-records.forms.accessRecord.actions.back"}}
          </LinkTo>
        </div>
      </div>
    </TpkForm>
  </template>
}

export const pageObject = create({
  scope: '[data-test-access-record-form]',
  accessedAt: fillable(
    '[data-test-tpk-prefab-datepicker-container="accessedAt"] input'
  ),
  // accessorRef is now an ember-power-select trigger (users habilités), not a
  // plain input: open it then pick an option via power-select test helpers.
  openAccessor: clickable(
    '[data-test-tpk-prefab-select-container="accessorRef"] .ember-power-select-trigger'
  ),
  dataSubjectRef: fillable(
    '[data-test-tpk-prefab-input-container="dataSubjectRef"] input'
  ),
  // Select fields are ember-power-select triggers (not plain inputs): the
  // page object only exposes a clickable trigger; tests pick options via the
  // power-select test helpers (clickTrigger + selectChoose-style click).
  openAccessType: clickable(
    '[data-test-tpk-prefab-select-container="accessType"] .ember-power-select-trigger'
  ),
  openPurpose: clickable(
    '[data-test-tpk-prefab-select-container="purpose"] .ember-power-select-trigger'
  ),
  openLegalBasis: clickable(
    '[data-test-tpk-prefab-select-container="legalBasis"] .ember-power-select-trigger'
  ),
  openDataCategories: clickable(
    '[data-test-tpk-prefab-select-container="dataCategories"] .ember-power-select-trigger'
  ),
  // sourceSystem is now a referential-backed select (creatable) instead of a
  // plain input: open the trigger, or use the "+ Ajouter" affordance below.
  openSourceSystem: clickable(
    '[data-test-tpk-prefab-select-container="sourceSystem"] .ember-power-select-trigger'
  ),
  clickAddSourceSystem: clickable('[data-test-add-source-system]'),
  fillNewSourceSystem: fillable('[data-test-new-source-system-input]'),
  clickSaveSourceSystem: clickable('[data-test-save-source-system]'),
  justification: fillable(
    '[data-test-tpk-prefab-textarea-container="justification"] textarea'
  ),
  submit: clickable('button[type="submit"]'),
});
