#!/usr/bin/env python
# -*- encoding: utf-8 -*-

# Author: Paolo De Stefani
# Contact: paolo <at> paolodestefani <dot> it
# Copyright (C) 2026 Paolo De Stefani
# License: GPL v3

# This file is part of pySagra.
#
# pySagra is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# pySagra is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with pySagra.  If not, see <http://www.gnu.org/licenses/>.

"""Statistical analysis: sales and consumption

This module contains a tree view of the sales, or of the consumption, grouped by
event, day, day part, department and item in the order chosen by the user, with
quantity and amount for every group

"""

# standard library
import csv
import os
from decimal import Decimal
from enum import IntEnum
from enum import StrEnum
import logging
from typing import Any
from typing import Optional
from typing import cast

# PySide6
from PySide6.QtCore import Qt
from PySide6.QtCore import QObject
from PySide6.QtCore import QSettings
from PySide6.QtCore import QUrl
from PySide6.QtCore import QLocale
from PySide6.QtCore import QAbstractItemModel
from PySide6.QtCore import QSortFilterProxyModel
from PySide6.QtCore import QModelIndex
from PySide6.QtCore import QPersistentModelIndex
from PySide6.QtGui import QAction
from PySide6.QtGui import QFont
from PySide6.QtGui import QDesktopServices
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QMessageBox
from PySide6.QtWidgets import QFileDialog
from PySide6.QtWidgets import QLineEdit

# application modules
from App import session
from App.Common.L10n import _tr
from App.Common.L10n import formatNumber
from App.Common.ExceptionHandler import gui_exception_context
from App.Database.Settings import Settings
from App.Database.Lookup import event_lookup
from App.Database.Statistics import load_sales_analysis_data
from App.Database.Statistics import load_consumption_analysis_data
from App.Database.AbstractModels.TreeModel import TreeItem
from App.Ui.StatisticalAnalysisWidget import Ui_StatisticalAnalysisWidget
from App.Widget.Delegate import GenericDelegate
from App.Widget.Delegate import QuantityDelegate
from App.Widget.Delegate import AmountDelegate
from App.Widget.Delegate import DecimalDelegate
from App.Widget.View import EnhancedTableView


# logger
logger = logging.getLogger(__name__)


# query columns
class sad(IntEnum):
    EVENT_ID        = 0
    EVENT           = 1
    DATE            = 2
    DAY_PART        = 3
    DEPARTMENT_ID   = 4
    DEPARTMENT      = 5
    DEP_SORTING     = 6
    ITEM_ID         = 7
    ITEM            = 8
    ITEM_SORTING    = 9
    QUANTITY        = 10
    AMOUNT          = 11
    INVENTORY       = 12   # the item has inventory control

# model columns
class sam(IntEnum):
    DESCRIPTION     = 0
    QUANTITY        = 1
    AMOUNT          = 2
    PERCENT         = 3

# grouping levels
class lvl(StrEnum):
    EVENT           = 'E' # E
    DAY             = 'D' # G
    DAY_PART        = 'P' # P
    DEPARTMENT      = 'R' # R
    ITEM            = 'I' # A

DEFAULT_LEVELS = [lvl.EVENT, lvl.DAY, lvl.DAY_PART, lvl.DEPARTMENT, lvl.ITEM]

# analysis types
class ant(StrEnum):
    SALES           = 'S'   # quantity and amount of the customer orders, by the item department
    CONSUMPTION     = 'C'   # delivered quantity of the department orders, kits exploded in their parts


def levelNames() -> list[tuple[str | None, str]]:
    return [(None, ''),
            (lvl.EVENT, _tr('StatisticalAnalysis', 'Event')),
            (lvl.DAY, _tr('StatisticalAnalysis', 'Day')),
            (lvl.DAY_PART, _tr('StatisticalAnalysis', 'Lunch/Dinner')),
            (lvl.DEPARTMENT, _tr('StatisticalAnalysis', 'Department')),
            (lvl.ITEM, _tr('StatisticalAnalysis', 'Item'))]


class StatisticalAnalysisModel(QAbstractItemModel):
    """Read only tree of the sales or of the consumptions: one node for each group of the chosen levels,
    every node with the quantity and amount of all the rows below it"""

    def __init__(self, parent: Optional[QObject] = None) -> None:
        super().__init__(parent)
        self.rows: list[tuple] = []
        self.levels: list[str] = list(DEFAULT_LEVELS)
        self.analysis: str = ant.SALES   # the consumptions have no amount: the percent is on the quantity
        self.onlyInventory = False       # consumptions of the items with inventory control only
        self.rootItem = TreeItem({})
        self.columns = (_tr('StatisticalAnalysis', 'Description'),
                        _tr('StatisticalAnalysis', 'Quantity'),
                        _tr('StatisticalAnalysis', 'Amount'),
                        _tr('StatisticalAnalysis', '% of group'))

    def setRows(self, rows: list[tuple], analysis: str) -> None:
        self.rows = rows
        self.analysis = analysis
        self.build()

    def setLevels(self, levels: list[str]) -> None:
        self.levels = levels
        self.build()

    def setOnlyInventory(self, only: bool) -> None:
        self.onlyInventory = only
        self.build()

    def build(self) -> None:
        "Group the rows by the levels, summing quantity and amount on every node"
        locale: QLocale = session['qlocale']
        lunch, dinner = _tr('StatisticalAnalysis', 'Lunch'), _tr('StatisticalAnalysis', 'Dinner')
        self.beginResetModel()
        # itemData: description, quantity, amount, sort key
        self.rootItem = TreeItem({0: None, 1: Decimal(0), 2: Decimal(0), 3: None})
        nodes: dict[tuple, TreeItem] = {}   # (parent node id, group key): node
        sort: Any
        for n, r in enumerate(self.rows):
            if self.onlyInventory and self.analysis == ant.CONSUMPTION and not r[sad.INVENTORY]:
                continue
            node = self.rootItem
            for level in self.levels:
                # group key, shown description and natural sort key of the level
                match level:
                    case lvl.EVENT:
                        key, desc, sort = r[sad.EVENT_ID], r[sad.EVENT], n   # the rows come in event order
                    case lvl.DAY:
                        key, desc, sort = r[sad.DATE], locale.toString(r[sad.DATE], 'ddd ') + locale.toString(
                            r[sad.DATE], QLocale.FormatType.ShortFormat), r[sad.DATE].toJulianDay()
                    case lvl.DAY_PART:
                        key, desc, sort = r[sad.DAY_PART], lunch if r[sad.DAY_PART] == 'L' else dinner, r[sad.DAY_PART] != 'L'
                    case lvl.DEPARTMENT:
                        key, desc, sort = r[sad.DEPARTMENT_ID], r[sad.DEPARTMENT], (r[sad.DEP_SORTING], r[sad.DEPARTMENT])
                    case lvl.ITEM:
                        key, desc, sort = r[sad.ITEM_ID], r[sad.ITEM], (r[sad.ITEM_SORTING], r[sad.ITEM])
                child = nodes.get((id(node), key))
                if child is None:
                    child = TreeItem({0: desc, 1: Decimal(0), 2: Decimal(0), 3: sort}, node)
                    node.appendChild(child)
                    nodes[(id(node), key)] = child
                node = child
            # the row adds to every node of its path
            path: TreeItem | None = node
            while path is not None:
                path.itemData[1] += r[sad.QUANTITY]
                path.itemData[2] += r[sad.AMOUNT]
                path = path.parent()
        self.endResetModel()

    def total(self) -> tuple[Decimal, Decimal]:
        return self.rootItem.itemData[1], self.rootItem.itemData[2]

    def rowCount(self, parent: QModelIndex | QPersistentModelIndex = QModelIndex()) -> int:
        if parent.column() > 0:
            return 0
        return self.getItem(parent).childCount()

    def columnCount(self, parent: QModelIndex | QPersistentModelIndex = QModelIndex()) -> int:
        return len(self.columns)

    def getItem(self, index: QModelIndex | QPersistentModelIndex) -> TreeItem:
        return index.internalPointer() if index.isValid() else self.rootItem

    def index(self, row: int, column: int, parent: QModelIndex | QPersistentModelIndex = QModelIndex()) -> QModelIndex:
        child = self.getItem(parent).child(row)
        return self.createIndex(row, column, child) if child else QModelIndex()

    def parent(self, index: Optional[QModelIndex | QPersistentModelIndex] = None) -> Any:
        if index is None:   # QObject.parent()
            return super().parent()
        if not index.isValid():
            return QModelIndex()
        parentItem = self.getItem(index).parent()
        if parentItem is None or parentItem is self.rootItem:
            return QModelIndex()
        return self.createIndex(parentItem.childNumber(), 0, parentItem)

    def headerData(self, section: int, orientation: Qt.Orientation, role: int = Qt.ItemDataRole.DisplayRole) -> Any:
        if orientation == Qt.Orientation.Horizontal and role == Qt.ItemDataRole.DisplayRole:
            return self.columns[section]
        return None

    def data(self, index: QModelIndex | QPersistentModelIndex, role: int = Qt.ItemDataRole.DisplayRole) -> Any:
        if not index.isValid():
            return None
        item = self.getItem(index)
        col = index.column()
        match role:
            case Qt.ItemDataRole.DisplayRole | Qt.ItemDataRole.EditRole:
                if col == sam.PERCENT:
                    value = 1 if self.analysis == ant.CONSUMPTION else 2
                    group = cast(TreeItem, item.parent()).itemData[value]
                    return (item.itemData[value] * 100 / group).quantize(Decimal('0.01')) if group else None
                if col == sam.DESCRIPTION and role == Qt.ItemDataRole.EditRole:
                    return item.itemData[3]   # natural order of the level
                return item.itemData[col]
            case Qt.ItemDataRole.FontRole if item.childCount():
                font = QFont()
                font.setBold(True)
                return font
            case Qt.ItemDataRole.TextAlignmentRole if col != sam.DESCRIPTION:
                return Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter
        return None


class StatisticalAnalysisProxyModel(QSortFilterProxyModel):
    "Sort the nodes of each group by the edit role value, which can be any python object"

    def lessThan(self, left: QModelIndex | QPersistentModelIndex, right: QModelIndex | QPersistentModelIndex) -> bool:
        a, b = left.data(Qt.ItemDataRole.EditRole), right.data(Qt.ItemDataRole.EditRole)
        if a is None or b is None:
            return a is None and b is not None
        return a < b


def statisticalAnalysis(action: QAction, checked: bool = False) -> None:
    "Statistical analysis"
    logger.info('Starting Statistical analysis Form')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    if not auth[0]: # no read permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('StatisticalAnalysis', 'No access right to this feature'))
        return
    w = StatisticalAnalysisForm(mw, title)
    mw.addTab(title, w)
    logger.info('Statistical analysis Form added to main window')


class StatisticalAnalysisForm(QWidget):

    def __init__(self, parent: QWidget, title: str) -> None:
        super().__init__(parent)
        self.tabName = title
        self.helpLink = "help/statistical_analysis.html"
        self.ui = Ui_StatisticalAnalysisWidget()
        self.ui.setupUi(self)
        self.model = StatisticalAnalysisModel(self)
        self.proxy = StatisticalAnalysisProxyModel(self)
        self.proxy.setSourceModel(self.model)
        view = self.ui.treeView
        view.setModel(self.proxy)
        view.setLayoutName('StatisticalAnalysis')
        view.setItemDelegate(GenericDelegate(self))
        view.setItemDelegateForColumn(sam.QUANTITY, QuantityDelegate(self))
        view.setItemDelegateForColumn(sam.AMOUNT, AmountDelegate(self))
        view.setItemDelegateForColumn(sam.PERCENT, DecimalDelegate(self, 2))
        view.setSortingEnabled(True)
        view.sortByColumn(sam.DESCRIPTION, Qt.SortOrder.AscendingOrder)
        # the description is indented by the levels: twice the default width
        view.setColumnWidth(sam.DESCRIPTION, 2 * view.header().defaultSectionSize())
        # analysis type, as last used
        st = QSettings()
        self.ui.comboBoxAnalysis.addItem(_tr('StatisticalAnalysis', 'Sales'), ant.SALES)
        self.ui.comboBoxAnalysis.addItem(_tr('StatisticalAnalysis', 'Consumption'), ant.CONSUMPTION)
        self.ui.comboBoxAnalysis.setCurrentIndex(max(0, self.ui.comboBoxAnalysis.findData(
            st.value("StatisticalAnalysis/Analysis", ant.SALES))))
        # events to analyse, none checked means all; at first the current event is checked,
        # without one the most recent: all the events of many years take a while to read
        events = self.ui.comboBoxEvent
        event_list = event_lookup()   # most recent first
        for event_id, desc in event_list:
            events.addItem(desc, event_id)
        if session.get('event_id'):
            events.setCheckedData([session['event_id']])
        elif event_list:
            events.setCheckedData([event_list[0][0]])
        cast(QLineEdit, events.lineEdit()).setPlaceholderText(_tr('StatisticalAnalysis', 'All events'))
        # the analysis type and the checked events are read with the Reload of the toolbar only:
        # many events are checked with many clicks, and reading them takes a while
        # grouping levels, as last used
        stored = st.value("StatisticalAnalysis/Levels", DEFAULT_LEVELS) or DEFAULT_LEVELS
        # a list of one value comes back as a string
        levels: list = [stored] if isinstance(stored, str) else list(cast(list, stored))
        self.levelCombos = (self.ui.comboBoxLevel1, self.ui.comboBoxLevel2, self.ui.comboBoxLevel3,
                            self.ui.comboBoxLevel4, self.ui.comboBoxLevel5)
        for n, combo in enumerate(self.levelCombos):
            for code, name in levelNames():
                combo.addItem(name, code)
            combo.setCurrentIndex(max(0, combo.findData(levels[n] if n < len(levels) else None)))
            combo.currentIndexChanged.connect(self.changeLevels)
        self.model.levels = self.chosenLevels()
        # consumptions of the items with inventory control only, as last used: the rows
        # already read are grouped again, without reading them
        self.model.onlyInventory = cast(bool, st.value("StatisticalAnalysis/OnlyInventory", False, bool))
        self.ui.checkBoxInventory.setChecked(self.model.onlyInventory)
        self.ui.checkBoxInventory.toggled.connect(self.changeOnlyInventory)
        self.ui.pushButtonExpand.clicked.connect(view.expandAll)
        self.ui.pushButtonCollapse.clicked.connect(view.collapseAll)
        self.reload()

    def updateEditStatus(self) -> None:
        "Only reload and export in the main window toolbar"
        # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
        # FILTER, CHANGE, REPORT, EXPORT
        session['mainwin'].updateEditStatus((False, False, False, True, False, False, False, False,
                                             False, False, False, True), -1, -1)

    def chosenLevels(self) -> list[str]:
        "Levels of the combo boxes, without empty and repeated ones"
        levels: list[str] = []
        for combo in self.levelCombos:
            if combo.currentData() and combo.currentData() not in levels:
                levels.append(combo.currentData())
        return levels

    def changeLevels(self) -> None:
        "Group again the rows already read"
        levels = self.chosenLevels()
        QSettings().setValue("StatisticalAnalysis/Levels", levels)
        self.model.setLevels(levels)

    def changeOnlyInventory(self, only: bool) -> None:
        "Group again the rows already read, with or without the items without inventory control"
        QSettings().setValue("StatisticalAnalysis/OnlyInventory", only)
        self.model.setOnlyInventory(only)
        self.showTotals()

    def showTotals(self) -> None:
        quantity, amount = self.model.total()
        setting = Settings()
        self.ui.lineEditTotalQuantity.setText(formatNumber(quantity, setting['quantity_decimal_places']))
        self.ui.lineEditTotalAmount.setText(formatNumber(amount, setting['amount_decimal_places']))

    def reload(self) -> None:
        "Read again the sales or the consumptions of the chosen events"
        analysis = self.ui.comboBoxAnalysis.currentData()
        QSettings().setValue("StatisticalAnalysis/Analysis", analysis)
        load = load_consumption_analysis_data if analysis == ant.CONSUMPTION else load_sales_analysis_data
        with gui_exception_context(self, _tr('StatisticalAnalysis', 'Statistical analysis')):
            self.model.setRows(load(cast(list[int], self.ui.comboBoxEvent.currentData())), analysis)
        # the consumptions have no amount, and only them can leave out the items without inventory control
        sales = self.model.analysis == ant.SALES
        self.ui.treeView.setColumnHidden(sam.AMOUNT, not sales)
        self.ui.labelTotalAmount.setVisible(sales)
        self.ui.lineEditTotalAmount.setVisible(sales)
        self.ui.checkBoxInventory.setVisible(not sales)
        self.showTotals()

    def export(self) -> None:
        """Every node in a CSV row: the description of its level and of the levels above, quantity,
        amount (sales only) and percent"""
        st = QSettings()
        file_name, _ = QFileDialog.getSaveFileName(self,
                                                   _tr("View", "Select file name and path"),
                                                   str(st.value("EnhancedTableView/ExportPath", os.getcwd())),
                                                   _tr("View", "Comma separated values (*.csv);;All files (*.*)"))
        if not file_name:
            return
        names = dict(levelNames())
        levels = self.model.levels
        columns = [c for c in (sam.QUANTITY, sam.AMOUNT, sam.PERCENT)
                   if c != sam.AMOUNT or self.model.analysis == ant.SALES]
        # the decimals of the settings, as shown by the view
        setting = Settings()
        places = {sam.QUANTITY: setting['quantity_decimal_places'],
                  sam.AMOUNT: setting['amount_decimal_places'],
                  sam.PERCENT: 1}
        rows: list[list] = []

        def walk(parent: QModelIndex, path: list) -> None:
            # the nodes in the order shown by the view
            for r in range(self.proxy.rowCount(parent)):
                idx = self.proxy.index(r, 0, parent)
                values = [self.proxy.index(r, c, parent).data() for c in columns]
                values = [None if v is None else round(v, places[c]) for v, c in zip(values, columns)]
                here = path + [idx.data()]
                rows.append(here + [None] * (len(levels) - len(here)) + values)
                walk(idx, here)
        walk(QModelIndex(), [])
        try:
            # with the BOM Excel reads the file as UTF-8, without it the accented letters go wrong
            with open(file_name, 'w', encoding="utf-8-sig", newline='') as f:
                writer = csv.writer(f, delimiter=';', quotechar='"', quoting=csv.QUOTE_MINIMAL)
                writer.writerow([names[i] for i in levels] + [self.model.columns[c] for c in columns])
                for row in rows:
                    writer.writerow([EnhancedTableView._csvValue(v) for v in row])
        except Exception as err:
            QMessageBox.critical(self,
                                 _tr('MessageDialog', "Critical"),
                                 _tr('View', "Unable to write to filename: {}\nError: {}").format(file_name, err))
            return
        st.setValue("EnhancedTableView/ExportPath", os.path.dirname(file_name))
        if QMessageBox.question(self,
                                _tr('MessageDialog', "Question"),
                                _tr('View', "Export data completed.\nOpen the generated file?"),
                                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
                                ) == QMessageBox.StandardButton.Yes:
            QDesktopServices.openUrl(QUrl.fromLocalFile(file_name))
