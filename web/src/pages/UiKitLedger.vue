<script setup lang="ts">
import { ref } from "vue";
import { locale } from "@/i18n";
import { formatAmount } from "@/money";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox, { type Option } from "@/ui/UiCombobox.vue";
import UiTextField from "@/ui/UiTextField.vue";

type Op = {
  id: number;
  description: string;
  category: string;
  account: string;
  tags: string[];
  amount: string;
  currency: string;
  kind: "expense" | "income" | "transfer";
  lines?: [string, string][];
  corrected?: boolean;
  note?: string;
};

const accounts = [
  { name: "Карта Uzcard", balance: "12480000.00", currency: "UZS" },
  { name: "Наличные", balance: "1350000.00", currency: "UZS" },
  { name: "Депозит в Капиталбанке до марта 2027", balance: "35000000.00", currency: "UZS" },
  { name: "Наличные USD", balance: "1240.00", currency: "USD" },
];
const debts = [
  { name: "Саша должен", balance: "500000.00", currency: "UZS" },
  { name: "Кредитка", balance: "-1099500.00", currency: "UZS" },
];
const days: { title: string; spent: string; ops: Op[] }[] = [
  {
    title: "Сегодня, 12 ноября",
    spent: "216500.00",
    ops: [
      {
        id: 1,
        description: "Корзинка",
        category: "Еда",
        account: "Карта Uzcard",
        tags: ["Дом"],
        amount: "184500.00",
        currency: "UZS",
        kind: "expense",
      },
      {
        id: 2,
        description: "Яндекс Go",
        category: "Транспорт",
        account: "Карта Uzcard",
        tags: [],
        amount: "32000.00",
        currency: "UZS",
        kind: "expense",
      },
    ],
  },
  {
    title: "Вчера, 11 ноября",
    spent: "365000.00",
    ops: [
      {
        id: 3,
        description: "Makro",
        category: "Еда, Хозтовары",
        account: "Кредитка",
        tags: [],
        amount: "300000.00",
        currency: "UZS",
        kind: "expense",
        lines: [
          ["Еда", "200000.00"],
          ["Хозтовары", "100000.00"],
        ],
      },
      {
        id: 4,
        description: "С наличных на карту",
        category: "Перевод",
        account: "Наличные → Карта Uzcard",
        tags: [],
        amount: "500000.00",
        currency: "UZS",
        kind: "transfer",
      },
      {
        id: 5,
        description: "Кофе с Олей",
        category: "Развлечения",
        account: "Наличные",
        tags: ["Друзья"],
        amount: "65000.00",
        currency: "UZS",
        kind: "expense",
        corrected: true,
      },
    ],
  },
  {
    title: "10 ноября",
    spent: "",
    ops: [
      {
        id: 6,
        description: "Зарплата за октябрь",
        category: "Зарплата",
        account: "Карта Uzcard",
        tags: ["Работа"],
        amount: "15000000.00",
        currency: "UZS",
        kind: "income",
      },
      {
        id: 7,
        description: "Обмен 100 USD",
        category: "Обмен",
        account: "Наличные USD → Карта Uzcard",
        tags: [],
        amount: "1270000.00",
        currency: "UZS",
        kind: "transfer",
        note: "−100.00 USD",
      },
      {
        id: 8,
        description: "Подписка",
        category: "Развлечения",
        account: "Наличные USD",
        tags: [],
        amount: "9.99",
        currency: "USD",
        kind: "expense",
      },
    ],
  },
];

const categoryOptions: Option[] = [
  "Еда",
  "Транспорт",
  "Жильё",
  "Здоровье",
  "Развлечения",
  "Хозтовары",
].map((c) => ({ value: c, label: c }));
const accountOptions: Option[] = accounts.map((a) => ({
  value: a.name,
  label: a.name,
  hint: `${money(a.balance)} ${a.currency}`,
}));

const type = ref<"expense" | "income" | "transfer">("expense");
const entry = ref({
  description: "",
  category: null as string | null,
  account: "Карта Uzcard" as string | null,
  amount: null as string | null,
});
const editing = ref<number | null>(2);
const edit = ref({
  description: "Яндекс Go",
  category: "Транспорт" as string | null,
  account: "Карта Uzcard" as string | null,
  amount: "32000.00" as string | null,
});

function money(value: string, exponent = 2) {
  return formatAmount(value, exponent, locale.value);
}

function startEdit(op: Op) {
  editing.value = op.id;
  edit.value = {
    description: op.description,
    category: op.category,
    account: op.account,
    amount: op.amount,
  };
}
</script>

<template>
  <div class="screen">
    <header class="top">
      <strong>Личное</strong>
      <nav class="nav">
        <a aria-current="page">Операции</a><a>Счета</a><a>Отчёт</a><a>Настройки</a>
      </nav>
      <span class="period">Ноябрь 2026</span>
    </header>

    <div class="body">
      <aside class="side">
        <section>
          <h3>Капитал</h3>
          <p class="worth num">{{ money("48230500.00") }} <small>UZS</small></p>
          <p class="worth num">{{ money("1240.00") }} <small>USD</small></p>
        </section>
        <section>
          <h3>Счета</h3>
          <ul class="accounts">
            <li v-for="a in accounts" :key="a.name" :class="{ active: a.name === 'Карта Uzcard' }">
              <span class="name">{{ a.name }}</span>
              <span class="num">{{ money(a.balance) }}</span>
            </li>
          </ul>
        </section>
        <section>
          <h3>Долги</h3>
          <ul class="accounts">
            <li v-for="a in debts" :key="a.name">
              <span class="name">{{ a.name }}</span>
              <span class="num" :class="{ negative: a.balance.startsWith('-') }">{{
                money(a.balance)
              }}</span>
            </li>
          </ul>
          <UiButton variant="quiet">+ Счёт</UiButton>
        </section>
      </aside>

      <main class="main">
        <form class="entry" @submit.prevent>
          <div class="segmented" role="group">
            <button
              v-for="[k, label] in [
                ['expense', 'Расход'],
                ['income', 'Доход'],
                ['transfer', 'Перевод'],
              ] as const"
              :key="k"
              type="button"
              :aria-pressed="type === k"
              @click="type = k"
            >
              {{ label }}
            </button>
          </div>
          <div class="entry-fields">
            <UiTextField v-model="entry.description" placeholder="Описание" />
            <UiCombobox
              v-model="entry.category"
              :options="categoryOptions"
              placeholder="Категория"
            />
            <UiCombobox v-model="entry.account" :options="accountOptions" placeholder="Счёт" />
            <UiAmountField v-model="entry.amount" :exponent="2" placeholder="0.00" />
            <UiButton type="submit" variant="primary">Записать</UiButton>
          </div>
        </form>

        <section v-for="day in days" :key="day.title" class="day">
          <header class="day-head">
            <span>{{ day.title }}</span>
            <span v-if="day.spent" class="num">−{{ money(day.spent) }}</span>
          </header>
          <template v-for="op in day.ops" :key="op.id">
            <div v-if="editing === op.id" class="edit">
              <div class="edit-fields">
                <UiTextField v-model="edit.description" />
                <UiCombobox v-model="edit.category" :options="categoryOptions" />
                <UiCombobox v-model="edit.account" :options="accountOptions" />
                <UiAmountField v-model="edit.amount" :exponent="2" />
              </div>
              <div class="edit-actions">
                <UiButton variant="danger">Удалить</UiButton>
                <span class="hint"
                  >Изменение суммы, счёта или категории сохранится новой версией</span
                >
                <UiButton @click="editing = null">Отмена <kbd>Esc</kbd></UiButton>
                <UiButton variant="primary" @click="editing = null"
                  >Сохранить <kbd>Enter</kbd></UiButton
                >
              </div>
            </div>
            <div
              v-else
              class="op"
              tabindex="0"
              @click="startEdit(op)"
              @keydown.enter="startEdit(op)"
            >
              <span class="desc">
                <span class="title"
                  >{{ op.description
                  }}<span v-if="op.corrected" class="badge">исправлено</span></span
                >
                <span class="sub">{{ op.category }}</span>
              </span>
              <span class="account">{{ op.account }}</span>
              <span class="tags"
                ><span v-for="tag in op.tags" :key="tag" class="tag">{{ tag }}</span></span
              >
              <span class="amount num" :class="op.kind">
                {{ op.kind === "income" ? "+" : op.kind === "expense" ? "−" : ""
                }}{{ money(op.amount) }}
                <small>{{ op.currency }}</small>
                <small v-if="op.note" class="note">{{ op.note }}</small>
              </span>
            </div>
            <div
              v-for="[category, amount] in editing === op.id ? [] : (op.lines ?? [])"
              :key="category"
              class="line"
            >
              <span>{{ category }}</span>
              <span class="num">−{{ money(amount) }}</span>
            </div>
          </template>
        </section>
      </main>
    </div>
  </div>
</template>

<style scoped>
.screen {
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  overflow: hidden;
  background: var(--bg);
  font-size: var(--text);
}
.top {
  display: flex;
  align-items: center;
  gap: var(--space-5);
  height: 48px;
  padding: 0 var(--space-4);
  border-bottom: 1px solid var(--rule);
  background: var(--panel);
}
.nav {
  display: flex;
  gap: var(--space-1);
}
.nav a {
  padding: var(--space-1) var(--space-3);
  border-radius: var(--radius);
  color: var(--muted);
  cursor: pointer;
}
.nav a:hover {
  color: var(--fg);
}
.nav a[aria-current] {
  color: var(--fg);
  background: var(--surface);
  font-weight: 500;
}
.period {
  margin-left: auto;
  color: var(--muted);
}
.body {
  display: grid;
  grid-template-columns: 260px minmax(0, 1fr);
  gap: var(--space-3);
  min-height: 560px;
}
:root:not([data-variant="panels"]) .body {
  gap: 0;
}
.side {
  display: flex;
  flex-direction: column;
  gap: var(--space-5);
  padding: var(--space-4);
  background: var(--panel);
  border-right: 1px solid var(--rule);
}
h3 {
  margin: 0 0 var(--space-2);
  font-size: var(--text-sm);
  font-weight: 500;
  color: var(--muted);
}
.worth {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
.worth small {
  font-size: var(--text-sm);
  font-weight: 400;
  color: var(--muted);
}
.accounts {
  margin: 0 calc(-1 * var(--space-2));
  padding: 0;
  list-style: none;
}
.accounts li {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  padding: 6px var(--space-2);
  border-radius: var(--radius);
  cursor: pointer;
}
.accounts li:hover {
  background: var(--surface);
}
.accounts li.active {
  background: var(--accent-soft);
}
.accounts .name {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.negative {
  color: var(--danger);
}
.main {
  min-width: 0;
  padding: var(--space-4) var(--space-5) var(--space-6);
  background: var(--panel);
}
:root[data-variant="panels"] .side,
:root[data-variant="panels"] .main {
  margin: var(--space-3) 0 var(--space-3) var(--space-3);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
}
:root[data-variant="panels"] .main {
  margin: var(--space-3) var(--space-3) var(--space-3) 0;
}
.entry {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding: var(--space-3);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--surface);
}
.segmented {
  display: flex;
  gap: 2px;
}
.segmented button {
  height: 26px;
  padding: 0 var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.segmented button[aria-pressed="true"] {
  background: var(--panel);
  color: var(--fg);
  font-weight: 500;
  box-shadow: 0 0 0 1px var(--rule-strong);
}
.entry-fields,
.edit-fields {
  display: grid;
  grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 1fr) 150px auto;
  gap: var(--space-2);
}
.edit-fields {
  grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 1fr) 150px;
}
.day {
  margin-top: var(--space-5);
}
.day-head {
  display: flex;
  justify-content: space-between;
  padding: 0 var(--space-2) var(--space-2);
  border-bottom: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.op {
  display: grid;
  grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 0.8fr) 170px;
  align-items: center;
  gap: var(--space-3);
  min-height: var(--row-h);
  padding: var(--space-1) var(--space-2);
  border-bottom: 1px solid var(--rule);
  cursor: pointer;
}
.op:hover {
  background: var(--surface);
}
.desc {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.title,
.sub,
.account {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.sub,
.account {
  color: var(--muted);
}
.sub {
  font-size: var(--text-sm);
}
.badge {
  margin-left: var(--space-2);
  padding: 0 var(--space-1);
  border: 1px solid var(--rule-strong);
  border-radius: 3px;
  color: var(--muted);
  font-size: var(--text-sm);
}
.tags {
  display: flex;
  gap: var(--space-1);
  overflow: hidden;
}
.tag {
  padding: 0 6px;
  border-radius: 3px;
  background: var(--surface);
  color: var(--muted);
  font-size: var(--text-sm);
}
.amount {
  text-align: right;
  font-weight: 500;
}
.amount small {
  margin-left: 2px;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 400;
}
.amount.income {
  color: var(--income);
}
.amount.transfer {
  color: var(--muted);
  font-weight: 400;
}
.amount .note {
  display: block;
}
.line {
  display: flex;
  justify-content: space-between;
  padding: 2px var(--space-2) 2px var(--space-5);
  border-bottom: 1px solid var(--rule);
  color: var(--muted);
  font-size: var(--text-sm);
}
.edit {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding: var(--space-2);
  border-bottom: 1px solid var(--rule);
  background: var(--accent-soft);
}
.edit-actions {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}
.edit-actions .hint {
  margin-left: auto;
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
