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

"""Sales analysis

This module contains a tree view of the sales grouped by event, day, day part,
department and item in the order chosen by the user, with quantity and amount
for every group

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
from PySide6.QtCore import QTimer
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
from App.Database.AbstractModels.TreeModel import TreeItem
from App.Ui.SalesAnalysisWidget import Ui_SalesAnalysisWidget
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

# model columns
class sam(IntEnum):
    DESCRIPTION     = 0
    QUANTITY        = 1
    AMOUNT          = 2
    PERCENT         = 3

# grouping levels
class lvl(StrEnum):
    EVENT           = 'E'
    DAY             = 'G'
    DAY_PART        = 'P'
    DEPARTMENT      = 'R'
    ITEM            = 'A'

DEFAULT_LEVELS = [lvl.EVENT, lvl.DAY, lvl.DAY_PART, lvl.DEPARTMENT, lvl.ITEM]


def levelNames() -> list[tuple[str | None, str]]:
    return [(None, ''),
            (lvl.EVENT, _tr('SalesAnalysis', 'Event')),
            (lvl.DAY, _tr('SalesAnalysis', 'Day')),
            (lvl.DAY_PART, _tr('SalesAnalysis', 'Lunch/Dinner')),
            (lvl.DEPARTMENT, _tr('SalesAnalysis', 'Department')),
            (lvl.ITEM, _tr('SalesAnalysis', 'Item'))]


class SalesAnalysisModel(QAbstractItemModel):
    """Read only tree of the sales: one node for each group of the chosen levels,
    every node with the quantity and amount of all the rows below it"""

    def __init__(self, parent: Optional[QObject] = None) -> None:
        super().__init__(parent)
        self.rows: list[tuple] = []
        self.levels: list[str] = list(DEFAULT_LEVELS)
        self.rootItem = TreeItem({})
        self.columns = (_tr('SalesAnalysis', 'Description'),
                        _tr('SalesAnalysis', 'Quantity'),
                        _tr('SalesAnalysis', 'Amount'),
                        _tr('SalesAnalysis', '% of group'))

    def setRows(self, rows: list[tuple]) -> None:
        self.rows = rows
        self.build()

    def setLevels(self, levels: list[str]) -> None:
        self.levels = levels
        self.build()

    def build(self) -> None:
        "Group the rows by the levels, summing quantity and amount on every node"
        locale: QLocale = session['qlocale']
        lunch, dinner = _tr('SalesAnalysis', 'Lunch'), _tr('SalesAnalysis', 'Dinner')
        self.beginResetModel()
        # itemData: description, quantity, amount, sort key
        self.rootItem = TreeItem({0: None, 1: Decimal(0), 2: Decimal(0), 3: None})
        nodes: dict[tuple, TreeItem] = {}   # (parent node id, group key): node
        sort: Any
        for n, r in enumerate(self.rows):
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
                    group = cast(TreeItem, item.parent()).itemData[2]
                    return (item.itemData[2] * 100 / group).quantize(Decimal('0.1')) if group else None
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


class SalesAnalysisProxyModel(QSortFilterProxyModel):
    "Sort the nodes of each group by the edit role value, which can be any python object"

    def lessThan(self, left: QModelIndex | QPersistentModelIndex, right: QModelIndex | QPersistentModelIndex) -> bool:
        a, b = left.data(Qt.ItemDataRole.EditRole), right.data(Qt.ItemDataRole.EditRole)
        if a is None or b is None:
            return a is None and b is not None
        return a < b


def salesAnalysis(action: QAction, checked: bool = False) -> None:
    "Sales analysis"
    logger.info('Starting Sales analysis Form')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    if not auth[0]: # no read permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('SalesAnalysis', 'No access right to this feature'))
        return
    w = SalesAnalysisForm(mw, title)
    mw.addTab(title, w)
    logger.info('Sales analysis Form added to main window')


class SalesAnalysisForm(QWidget):

    def __init__(self, parent: QWidget, title: str) -> None:
        super().__init__(parent)
        self.tabName = title
        self.helpLink = "help/sales_analysis.html"
        self.ui = Ui_SalesAnalysisWidget()
        self.ui.setupUi(self)
        self.model = SalesAnalysisModel(self)
        self.proxy = SalesAnalysisProxyModel(self)
        self.proxy.setSourceModel(self.model)
        view = self.ui.treeView
        view.setModel(self.proxy)
        view.setLayoutName('SalesAnalysis')
        view.setItemDelegate(GenericDelegate(self))
        view.setItemDelegateForColumn(sam.QUANTITY, QuantityDelegate(self))
        view.setItemDelegateForColumn(sam.AMOUNT, AmountDelegate(self))
        view.setItemDelegateForColumn(sam.PERCENT, DecimalDelegate(self, 1))
        view.setSortingEnabled(True)
        view.sortByColumn(sam.DESCRIPTION, Qt.SortOrder.AscendingOrder)
        # the description is indented by the levels: twice the default width
        view.setColumnWidth(sam.DESCRIPTION, 2 * view.header().defaultSectionSize())
        # events, the current one first if there is one
        # events to analyse, none checked means all; the current one checked at first
        events = self.ui.comboBoxEvent
        for event_id, desc in event_lookup():
            events.addItem(desc, event_id)
        events.setCheckedData([session['event_id']] if session.get('event_id') else [])
        cast(QLineEdit, events.lineEdit()).setPlaceholderText(_tr('SalesAnalysis', 'All events'))
        # read again a moment after the last check: no query for every click in the list
        self.reloadTimer = QTimer(self)
        self.reloadTimer.setSingleShot(True)
        self.reloadTimer.setInterval(400)
        self.reloadTimer.timeout.connect(self.reload)
        events.model().dataChanged.connect(self.reloadTimer.start)
        # grouping levels, as last used
        st = QSettings()
        stored = st.value("SalesAnalysis/Levels", DEFAULT_LEVELS) or DEFAULT_LEVELS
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
        QSettings().setValue("SalesAnalysis/Levels", levels)
        self.model.setLevels(levels)

    def reload(self) -> None:
        "Read again the sales of the chosen event"
        with gui_exception_context(self, _tr('SalesAnalysis', 'Sales analysis')):
            self.model.setRows(load_sales_analysis_data(cast(list[int], self.ui.comboBoxEvent.currentData())))
        quantity, amount = self.model.total()
        setting = Settings()
        self.ui.labelTotal.setText(_tr('SalesAnalysis', 'Total quantity: {0}   Total amount: {1}').format(
            formatNumber(quantity, setting['quantity_decimal_places']),
            formatNumber(amount, setting['amount_decimal_places'])))

    def export(self) -> None:
        "Every node in a CSV row: the description of its level and of the levels above, quantity, amount and percent"
        st = QSettings()
        file_name, _ = QFileDialog.getSaveFileName(self,
                                                   _tr("View", "Select file name and path"),
                                                   str(st.value("EnhancedTableView/ExportPath", os.getcwd())),
                                                   _tr("View", "Comma separated values (*.csv);;All files (*.*)"))
        if not file_name:
            return
        names = dict(levelNames())
        levels = self.model.levels
        rows: list[list] = []

        def walk(parent: QModelIndex, path: list) -> None:
            # the nodes in the order shown by the view
            for r in range(self.proxy.rowCount(parent)):
                idx = self.proxy.index(r, 0, parent)
                values = [self.proxy.index(r, c, parent).data() for c in (sam.QUANTITY, sam.AMOUNT, sam.PERCENT)]
                here = path + [idx.data()]
                rows.append(here + [None] * (len(levels) - len(here)) + values)
                walk(idx, here)
        walk(QModelIndex(), [])
        try:
            with open(file_name, 'w', encoding="utf-8", newline='') as f:
                writer = csv.writer(f, delimiter=';', quotechar='"', quoting=csv.QUOTE_MINIMAL)
                writer.writerow([names[i] for i in levels] + list(self.model.columns[1:]))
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
