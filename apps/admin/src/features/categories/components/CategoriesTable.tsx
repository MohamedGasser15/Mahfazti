import React from 'react';
import {
  Edit2,
  Trash2,
  RotateCcw,
  Archive,
  Check,
  Receipt,
} from 'lucide-react';
import { Card } from '../../../core/components/ui/Card';
import { Badge } from '../../../core/components/ui/Badge';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import type { CategoryItem } from '../types';
import { renderCategoryIcon } from '../utils/categoryIcons';

export interface CategoriesTableProps {
  categories: CategoryItem[];
  selectedIds: Set<number>;
  onToggleSelect: (id: number) => void;
  onSelectAll: () => void;
  onClearSelection: () => void;
  isAllSelected: boolean;
  onEdit: (category: CategoryItem) => void;
  onDelete: (category: CategoryItem) => void;
  onRestore: (category: CategoryItem) => void;
  isAr: boolean;
  embedded?: boolean;
}

export const CategoriesTable: React.FC<CategoriesTableProps> = ({
  categories,
  selectedIds,
  onToggleSelect,
  onSelectAll,
  onClearSelection,
  isAllSelected,
  onEdit,
  onDelete,
  onRestore,
  isAr,
  embedded = false,
}) => {
  const tableContent = (
    <div className="overflow-x-auto">
      <table className={tableClasses.table}>
        <thead className={tableClasses.thead}>
          <tr>
            {/* Select All Checkbox */}
            <th className="py-3.5 px-4 w-12 text-center">
              <button
                type="button"
                onClick={() => (isAllSelected ? onClearSelection() : onSelectAll())}
                className={`h-4 w-4 rounded flex items-center justify-center transition-all cursor-pointer border mx-auto ${
                  isAllSelected
                    ? 'bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] border-transparent'
                    : 'border-[var(--mf-border-strong)] bg-[var(--mf-input)] hover:bg-[var(--mf-hover)]'
                }`}
                title={
                  isAllSelected
                    ? isAr
                      ? 'إلغاء تحديد الكل'
                      : 'Deselect All'
                    : isAr
                    ? 'تحديد الكل'
                    : 'Select All'
                }
              >
                {isAllSelected && <Check className="h-3 w-3 stroke-[3]" />}
              </button>
            </th>
            <th className={tableClasses.th}>{isAr ? 'التصنيف' : 'Category'}</th>
            <th className={tableClasses.th}>{isAr ? 'النوع' : 'Type'}</th>
            <th className={tableClasses.th}>{isAr ? 'الحالة' : 'Status'}</th>
            <th className={tableClasses.thEnd}>{isAr ? 'المعاملات المرتبطة' : 'Transactions'}</th>
            <th className="py-3.5 px-4 2xl:px-5 w-32 text-center font-semibold whitespace-nowrap">{isAr ? 'الإجراءات' : 'Actions'}</th>
          </tr>
        </thead>
        <tbody className={tableClasses.tbody}>
          {categories.map((category) => {
            const isIncome = category.type === 'Income';
            const isSelected = selectedIds.has(category.id);
            const isArchived = !category.isActive;

            return (
              <tr
                key={category.id}
                className={`${tableClasses.tr} ${
                  isSelected ? 'bg-[var(--mf-surface-subtle)]' : ''
                }`}
              >
                {/* Checkbox */}
                <td className="py-3.5 px-4 text-center align-middle">
                  <button
                    type="button"
                    onClick={(e) => {
                      e.stopPropagation();
                      onToggleSelect(category.id);
                    }}
                    className={`h-4 w-4 rounded flex items-center justify-center transition-all cursor-pointer border mx-auto ${
                      isSelected
                        ? 'bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] border-transparent'
                        : 'border-[var(--mf-border-strong)] bg-[var(--mf-input)] hover:bg-[var(--mf-hover)]'
                    }`}
                    title={
                      isSelected
                        ? isAr
                          ? 'إلغاء التحديد'
                          : 'Deselect'
                        : isAr
                        ? 'تحديد'
                        : 'Select'
                    }
                  >
                    {isSelected && <Check className="h-3 w-3 stroke-[3]" />}
                  </button>
                </td>

                {/* Icon & Category Names */}
                <td className={tableClasses.td}>
                  <div className="flex items-center gap-3 min-w-[200px]">
                    <div
                      className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg text-white"
                      style={{
                        backgroundColor: category.color,
                      }}
                    >
                      {renderCategoryIcon(category.icon, 'h-4 w-4')}
                    </div>
                    <div className="min-w-0">
                      <p className="font-semibold text-[var(--mf-text-primary)] truncate">
                        {isAr ? category.nameAr : category.nameEn}
                      </p>
                      <p className="text-xs text-[var(--mf-text-secondary)] font-normal truncate">
                        {isAr ? category.nameEn : category.nameAr}
                      </p>
                    </div>
                  </div>
                </td>

                {/* Type */}
                <td className={tableClasses.td}>
                  <span className="text-sm font-medium text-[var(--mf-text-secondary)]">
                    {isIncome
                      ? isAr
                        ? 'إيراد'
                        : 'Income'
                      : isAr
                      ? 'مصروف'
                      : 'Expense'}
                  </span>
                </td>

                {/* Status Badge */}
                <td className={tableClasses.td}>
                  {isArchived ? (
                    <Badge variant="warning" className="text-[11px] font-bold tracking-wide gap-1">
                      <Archive className="h-3 w-3" />
                      <span>{isAr ? 'مؤرشف' : 'Archived'}</span>
                    </Badge>
                  ) : (
                    <Badge variant="success" className="text-[11px] font-bold tracking-wide">
                      {isAr ? 'نشط' : 'Active'}
                    </Badge>
                  )}
                </td>

                {/* Transaction Count Indicator */}
                <td className={tableClasses.tdEnd}>
                  <span className="inline-flex items-center justify-end gap-1.5 text-sm text-[var(--mf-text-secondary)]">
                    <Receipt className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
                    <span>{category.transactionCount}</span>
                    <span className="text-xs text-[var(--mf-text-muted)]">
                      {isAr ? 'معاملة' : category.transactionCount === 1 ? 'tx' : 'txs'}
                    </span>
                  </span>
                </td>

                {/* Actions */}
                <td className="py-3.5 px-4 2xl:px-5 text-center align-middle whitespace-nowrap">
                  <div className="flex items-center justify-center gap-1">
                    {isArchived ? (
                      <>
                        <button
                          type="button"
                          onClick={() => onRestore(category)}
                          className="rounded-lg px-2.5 py-1 text-xs font-semibold text-emerald-700 dark:text-emerald-300 bg-emerald-50 dark:bg-emerald-950/60 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 border border-emerald-200 dark:border-emerald-800/80 transition cursor-pointer flex items-center gap-1 shadow-2xs"
                          title={isAr ? 'استعادة وتفعيل التصنيف' : 'Restore & Activate Category'}
                        >
                          <RotateCcw className="h-3 w-3" />
                          <span>{isAr ? 'استرجاع' : 'Restore'}</span>
                        </button>

                        {category.transactionCount === 0 && (
                          <button
                            type="button"
                            onClick={() => onDelete(category)}
                            className="rounded-lg p-1.5 text-[var(--mf-text-muted)] hover:bg-rose-50 dark:hover:bg-rose-950/60 hover:text-rose-600 dark:hover:text-rose-300 border border-transparent hover:border-rose-200 dark:hover:border-rose-900/60 transition cursor-pointer"
                            title={isAr ? 'حذف نهائي من الأرشيف' : 'Delete permanently from archive'}
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        )}
                      </>
                    ) : (
                      <>
                        <button
                          type="button"
                          onClick={() => onEdit(category)}
                          className="rounded-lg p-1.5 text-[var(--mf-text-secondary)] hover:bg-[var(--mf-hover)] hover:text-[var(--mf-text-primary)] border border-transparent hover:border-[var(--mf-border)] transition-colors cursor-pointer"
                          title={isAr ? 'تعديل التصنيف' : 'Edit Category'}
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                        </button>
                        <button
                          type="button"
                          onClick={() => onDelete(category)}
                          className="rounded-lg p-1.5 text-[var(--mf-text-secondary)] hover:bg-rose-50 dark:hover:bg-rose-950/60 hover:text-rose-600 dark:hover:text-rose-300 border border-transparent hover:border-rose-200 dark:hover:border-rose-900/60 transition cursor-pointer"
                          title={
                            category.transactionCount > 0
                              ? isAr
                                ? 'أرشفة التصنيف'
                                : 'Archive Category'
                              : isAr
                              ? 'حذف التصنيف'
                              : 'Delete Category'
                          }
                        >
                          {category.transactionCount > 0 ? (
                            <Archive className="h-3.5 w-3.5 text-amber-500" />
                          ) : (
                            <Trash2 className="h-3.5 w-3.5" />
                          )}
                        </button>
                      </>
                    )}
                  </div>
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );

  if (embedded) return tableContent;

  return (
    <Card className="p-0 overflow-hidden bg-[var(--mf-surface)] border-[var(--mf-border)] shadow-none">
      {tableContent}
    </Card>
  );
};
