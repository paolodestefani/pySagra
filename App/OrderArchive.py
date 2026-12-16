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

"""Order archive

This module provides form and related classes for manage order archive

"""

# standard library
from decimal import Decimal
from decimal import ROUND_HALF_UP
from enum import IntEnum
from enum import StrEnum
import logging
from typing import cast

# PySide6
from PySide6.QtCore import Qt
from PySide6.QtCore import QTimer
from PySide6.QtCore import QDateTime
from PySide6.QtCore import QModelIndex
from PySide6.QtCore import QPersistentModelIndex
from PySide6.QtCore import QAbstractItemModel
from PySide6.QtGui import QAction
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QMessageBox
from PySide6.QtWidgets import QCheckBox
from PySide6.QtWidgets import QComboBox
from PySide6.QtWidgets import QStyleOptionViewItem

# application modules
from App import session
from App import currentIcon
from App.Database.Settings import Settings
from App.Database.Order import rebuild_order_departments
from App.Database.Order import order_export
from App.Database.PriceList import get_event_item_price
from App.Database.Department import department_list
from App.Database.Models import OrderHeaderIndexModel
from App.Database.Models import OrderHeaderModel
from App.Database.Models import OrderHeaderDepartmentModel
from App.Database.Models import OrderLineModel
from App.Database.Models import OrderDepartmentTreeModel
from App.Database.Lookup import item_all_lookup
from App.Database.Lookup import department_lookup
from App.Widget.Dialog import PrintDialog
from App.Widget.Delegate import GenericDelegate
from App.Widget.Delegate import QuantityDelegate
from App.Widget.Delegate import AmountDelegate
from App.Widget.Delegate import PriceDelegate
from App.Widget.Delegate import RelationDelegate
from App.Widget.Form import FormIndexManager
from App.Widget.Form import ev
from App.Ui.OrderWidget import Ui_OrderWidget
from App.Common.L10n import _tr
from App.Common.Scripting import scriptInit
from App.Common.Scripting import scriptMethod
from App.Common.ExceptionHandler import report_exception_context
from App.Common.ExceptionHandler import gui_exception_context
from App.Common.Xlsx import XlsxFile
from App.Common.Xlsx import ct
from App.Common.Xlsx import xlsxFileName
from App.Common.Xlsx import xlsxDone
from App.Report.Order import printOrderReport



# logger
logger = logging.getLogger(__name__)

# index model order header
class ordi(IntEnum):
    ID              = 0
    EVENT           = 1
    DESCEVENT       = 2
    DATE_TIME       = 3
    NUMBER          = 4
    DATE            = 5
    TIME            = 6
    STAT_DATE       = 7
    STAT_DAYPART    = 8
    CASH_DESK       = 9
    DELIVERY        = 10
    EP              = 11
    WO              = 12
    TABLE           = 13
    CUSTOMER        = 14
    COVERS          = 15
    AMOUNT          = 16
    DISCOUNT        = 17
    CASH            = 18
    CHANGE          = 19
    STATUS          = 20
    FULFILLMENT     = 21
    USER_INS        = 22
    DATE_INS        = 23
    USER_UPD        = 24
    DATE_UPD        = 25

# model order header
class ordh(IntEnum):
    ID              = 0
    EVENT           = 1
    DATE_TIME       = 2
    NUMBER          = 3
    DATE            = 4
    TIME            = 5
    STAT_DATE       = 6
    STAT_DAYPART    = 7
    CASH_DESK       = 8
    DELIVERY        = 9
    EP              = 10
    WO              = 11
    TABLE           = 12
    CUSTOMER        = 13
    CONTACT         = 14
    COVERS          = 15
    AMOUNT          = 16
    DISCOUNT        = 17
    CASH            = 18
    CHANGE          = 19
    STATUS          = 20
    FULFILLMENT     = 21
    USER_INS        = 22
    DATE_INS        = 23
    USER_UPD        = 24
    DATE_UPD        = 25

# model order header department
class ordhd(IntEnum):
    ID              = 0
    ID_HEADER       = 1
    DEPARTMENT      = 2
    NOTE            = 3
    OTHER           = 4
    BARCODE         = 5
    FULFILLMENT     = 6
    USER_INS        = 7
    DATE_INS        = 8
    USER_UPD        = 9
    DATE_UPD        = 10

# model order detail
class ordd(IntEnum):
    ID              = 0
    ID_HEADER       = 1
    ITEM            = 2
    VARIANTS        = 3
    QUANTITY        = 4
    PRICE           = 5
    AMOUNT          = 6

# tree model order detail department
class orddd(IntEnum):
    DEPARTMENT      = 0
    ITEM            = 1
    VARIANTS        = 2
    QUANTITY        = 3
    PARENT          = 4
    CHILD           = 5

# print copy
class pc(StrEnum):
    CUSTOMER        = 'C'
    COVER           = 'V'
    DEPARTMENT      = 'D'
    

def deliveryType():
    return [('T', _tr('OrderArchive', 'Table')),
            ('A', _tr('OrderArchive', 'Takeaway'))]
    
def dayPartMapping():
    return [('L', _tr('OrderArchive', 'Lunch')),
            ('D', _tr('OrderArchive', 'Dinner'))]

def orderStatus():
    return [('A', _tr('OrderArchive', 'Acquired')),
            ('I', _tr('OrderArchive', 'In progress')),
            ('P', _tr('OrderArchive', 'Processed'))]



class FulfillmentDelegate(GenericDelegate):
    """Processed state of a department: the fulfillment date or not processed.
    The editor is a choice between the two, processed keeps the date it already has"""

    def initStyleOption(self, option: QStyleOptionViewItem, index: QModelIndex | QPersistentModelIndex) -> None:
        super().initStyleOption(option, index)
        if index.data(Qt.ItemDataRole.EditRole) is None:
            option.text = _tr('OrderArchive', 'Not processed')

    def createEditor(self,  # type: ignore[override]
                     parent: QWidget,
                     option: QStyleOptionViewItem,
                     index: QModelIndex | QPersistentModelIndex) -> QComboBox:
        cb = QComboBox(parent)
        cb.addItems([_tr('OrderArchive', 'Not processed'), _tr('OrderArchive', 'Processed')])
        # same behaviour of the relation delegate: the list opens at once, a choice is written at once
        def choose() -> None:
            self.commitData.emit(cb)
            self.closeEditor.emit(cb)
        cb.activated.connect(choose)
        QTimer.singleShot(0, cb, cb.showPopup)
        return cb

    def loadEditor(self, editor: QWidget, index: QModelIndex | QPersistentModelIndex) -> None:
        cast(QComboBox, editor).setCurrentIndex(0 if index.data(Qt.ItemDataRole.EditRole) is None else 1)

    def saveEditor(self, editor: QWidget, model: QAbstractItemModel, index: QModelIndex | QPersistentModelIndex) -> None:
        if cast(QComboBox, editor).currentIndex() == 0:
            model.setData(index, None, Qt.ItemDataRole.EditRole)
        elif index.data(Qt.ItemDataRole.EditRole) is None:
            model.setData(index, QDateTime.currentDateTime(), Qt.ItemDataRole.EditRole)


def orderArchive(action: QAction, checked: bool = False) -> None:
    "Manage order archive"
    logger.info('Starting order archive Form')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    if not auth[0]: # no read permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('OrderArchive', 'No access right to this archive'))
        return
    ow = OrderForm(mw, title, auth)
    mw.addTab(title, ow)
    logger.info('Order archive Form added to main window')


class OrderForm(FormIndexManager):

    def __init__(self, parent: QWidget, title: str, auth: tuple) -> None:
        super().__init__(parent, auth)
        model = OrderHeaderModel(self)
        idxModel = OrderHeaderIndexModel(self)
        modelHeaDep = OrderHeaderDepartmentModel(self)
        modelDet = OrderLineModel(self)
        modelTreeDep = OrderDepartmentTreeModel(self)
        # on save the lines are split again by department (rebuild_order_departments)
        modelDet.newRecordDefault = {'quantity': 1}
        self.setModel(model, idxModel)
        self.addDetailRelation(modelHeaDep, ordi.ID, ordhd.ID_HEADER)
        self.addDetailRelation(modelDet, ordi.ID, ordd.ID_HEADER)
        self.addDetailRelation(modelTreeDep, ordi.ID, orddd.DEPARTMENT)
        self.tabName = title
        self.helpLink = "help/order_archive.html"
        # available status
        # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
        # FILTER, CHANGE, REPORT, EXPORT
        # no NEW: only the order entry creates orders, with department lines and inventory
        self.availableStatus = (False, True, True, True, True, True, True, True,
                                True, True, True, True)
        self.ui = Ui_OrderWidget()
        self.ui.setupUi(self)
        self.setIndexView(self.ui.tableView)
        self.ui.tableView.setLayoutName('OrderArchiveIndex')
        self.ui.tableView.setItemDelegate(GenericDelegate(self))
        self.ui.tableView.setItemDelegateForColumn(ordi.STAT_DAYPART, RelationDelegate(self, dayPartMapping))
        self.ui.tableView.setItemDelegateForColumn(ordi.DELIVERY, RelationDelegate(self, deliveryType))
        self.ui.tableView.setItemDelegateForColumn(ordi.STATUS, RelationDelegate(self, orderStatus))
        # mapper mappings
        self.mapper.addMapping(self.ui.lineEditCashDesk, ordh.CASH_DESK)
        self.mapper.addMapping(self.ui.spinBoxNumber, ordh.NUMBER)
        self.mapper.addMapping(self.ui.dateEditDate, ordh.DATE)
        self.mapper.addMapping(self.ui.timeEditTime, ordh.TIME)
        self.ui.comboBoxDelivery.setItemList(deliveryType())
        self.mapper.addMapping(self.ui.checkBoxElectronicPayment, ordh.EP)
        self.mapper.addMapping(self.ui.checkBoxWebOrder, ordh.WO)
        self.mapper.addMapping(self.ui.comboBoxDelivery, ordh.DELIVERY)
        self.mapper.addMapping(self.ui.lineEditTableNumber, ordh.TABLE)
        self.mapper.addMapping(self.ui.spinBoxCovers, ordh.COVERS)
        self.mapper.addMapping(self.ui.doubleSpinBoxTotalAmount, ordh.AMOUNT)
        self.mapper.addMapping(self.ui.doubleSpinBoxDiscount, ordh.DISCOUNT)
        self.mapper.addMapping(self.ui.doubleSpinBoxCash, ordh.CASH)
        self.mapper.addMapping(self.ui.doubleSpinBoxChange, ordh.CHANGE)
        self.mapper.addMapping(self.ui.lineEditCustomerName, ordh.CUSTOMER)
        self.mapper.addMapping(self.ui.lineEditCustomerContact, ordh.CONTACT)
        self.ui.comboBoxStatus.setItemList(orderStatus())
        self.mapper.addMapping(self.ui.comboBoxStatus, ordh.STATUS)
        self.mapper.addMapping(self.ui.dateTimeEditFullfillment, ordh.FULFILLMENT)
        # number, date and time decide event, statistical date and numbering: they stay as they are;
        # the fulfillment date follows the departments
        self.ui.spinBoxNumber.setReadOnly(True)
        self.ui.dateEditDate.setReadOnly(True)
        self.ui.timeEditTime.setReadOnly(True)
        self.ui.dateTimeEditFullfillment.setReadOnly(True)
        # a status chosen by the user goes to all the departments
        self.ui.comboBoxStatus.activated.connect(self.statusChosen)
        # details tableView
        self.ui.tableViewDetails.setModel(modelDet)
        self.ui.tableViewDetails.setLayoutName('OrderArchiveDetail')
        self.ui.tableViewDetails.setItemDelegateForColumn(ordd.ITEM, RelationDelegate(self, item_all_lookup))
        self.ui.tableViewDetails.setItemDelegateForColumn(ordd.QUANTITY, QuantityDelegate(self))
        self.ui.tableViewDetails.setItemDelegateForColumn(ordd.PRICE, PriceDelegate(self))
        self.ui.tableViewDetails.setItemDelegateForColumn(ordd.AMOUNT, AmountDelegate(self))
        self.ui.pushButtonAdd.setIcon(currentIcon['edit_add'])
        self.ui.pushButtonRemove.setIcon(currentIcon['edit_remove'])
        self.ui.pushButtonAdd.clicked.connect(self.ui.tableViewDetails.add)
        self.ui.pushButtonRemove.clicked.connect(self.ui.tableViewDetails.remove)
        modelDet.dataChanged.connect(self.lineChanged)
        modelDet.rowsRemoved.connect(self.updateTotals)
        # department details treeView
        self.ui.treeViewDepartmentDetails.setModel(modelTreeDep)
        self.ui.treeViewDepartmentDetails.setLayoutName('OrderArchiveDepartmentDetails')
        self.ui.treeViewDepartmentDetails.setItemDelegate(GenericDelegate(self))
        self.ui.treeViewDepartmentDetails.setItemDelegateForColumn(orddd.QUANTITY, QuantityDelegate(self))
        # header department tableView
        self.ui.tableViewDepartmentHeader.setModel(modelHeaDep)
        self.ui.tableViewDepartmentHeader.setLayoutName('OrderArchiveDepartment')
        self.ui.tableViewDepartmentHeader.setItemDelegateForColumn(ordhd.DEPARTMENT, RelationDelegate(self, department_lookup))
        self.ui.tableViewDepartmentHeader.setItemDelegateForColumn(ordhd.FULFILLMENT, FulfillmentDelegate(self))
        # store setting on form creation
        self.setting = Settings()
        # decimals on amount
        decs = self.setting['amount_decimal_places']
        self.ui.doubleSpinBoxTotalAmount.setDecimals(decs)
        self.ui.doubleSpinBoxDiscount.setDecimals(decs)
        self.ui.doubleSpinBoxCash.setDecimals(decs)
        self.ui.doubleSpinBoxChange.setDecimals(decs)
        # enable/disable widget satus
        self.ui.checkBoxPrintCustomerCopy.setDisabled(True)
        self.ui.checkBoxPrintCoverCopy.setDisabled(True)
        self.mapper.currentIndexChanged.connect(self.updateFormWidgets)
        # create departments checkboxes
        self.depCopy = dict()
        for i, dep in department_list(only_active=False, include_menu=False):
            self.depCopy[i] = QCheckBox(dep, self)
            self.depCopy[i].setEnabled(self.setting['print_department_copy'])
            self.ui.groupBoxReprint.layout().addWidget(self.depCopy[i])
        self.ui.pushButtonPrint.clicked.connect(self.reprint)
        # start with open filters dialog
        self.setFilters()
        self.toFirst()
        # scripting init
        self.script = scriptInit(self)

    def updateFormWidgets(self):
        "Enable/disable widgets"
        self.ui.checkBoxPrintCustomerCopy.setEnabled(self.setting['print_customer_copy'])
        row = self.mapper.currentIndex()
        delivery_type = self.model.data(self.model.index(row, ordh.DELIVERY), Qt.ItemDataRole.EditRole)
        if delivery_type == 'T':
            if self.setting['print_cover_copy']:
                self.ui.checkBoxPrintCoverCopy.setEnabled(True)
            self.ui.lineEditTableNumber.setEnabled(True)
        else:
            self.ui.checkBoxPrintCoverCopy.setDisabled(True)
            self.ui.lineEditTableNumber.setDisabled(True)

    def statusChosen(self, index: int) -> None:
        "Processed or acquired chosen for the order: all the departments get it, in progress changes none"
        status = self.ui.comboBoxStatus.itemData(index)
        model = self.ui.tableViewDepartmentHeader.model()
        for row in range(model.rowCount()):
            idx = model.index(row, ordhd.FULFILLMENT)
            processed = idx.data(Qt.ItemDataRole.EditRole) is not None
            if status == 'P' and not processed:
                model.setData(idx, QDateTime.currentDateTime(), Qt.ItemDataRole.EditRole)
            elif status == 'A' and processed:
                model.setData(idx, None, Qt.ItemDataRole.EditRole)

    def lineChanged(self, topLeft: QModelIndex, bottomRight: QModelIndex, roles: list | None = None) -> None:
        "A new item takes the price of the event price list, item, quantity and price give the amount"
        # one cell changed by the user, the rows read back after a save change all the columns
        if topLeft != bottomRight or topLeft.column() not in (ordd.ITEM, ordd.QUANTITY, ordd.PRICE):
            return
        model = self.ui.tableViewDetails.model()
        row = topLeft.row()
        if topLeft.column() == ordd.ITEM and topLeft.data(Qt.ItemDataRole.EditRole) is not None:
            event_id = self.model.data(self.model.index(0, ordh.EVENT), Qt.ItemDataRole.EditRole)
            with gui_exception_context(self, _tr('OrderArchive', 'Item price')):
                price = get_event_item_price(event_id, topLeft.data(Qt.ItemDataRole.EditRole))
                if price is not None and model.setData(model.index(row, ordd.PRICE), price, Qt.ItemDataRole.EditRole):
                    return  # the price change computes the amount
        quantity = model.index(row, ordd.QUANTITY).data(Qt.ItemDataRole.EditRole) or 0
        price = model.index(row, ordd.PRICE).data(Qt.ItemDataRole.EditRole) or 0
        amount = (Decimal(str(quantity)) * Decimal(str(price))).quantize(
            Decimal(1).scaleb(-self.setting['amount_decimal_places']), ROUND_HALF_UP)
        model.setData(model.index(row, ordd.AMOUNT), amount, Qt.ItemDataRole.EditRole)
        self.updateTotals()

    def updateTotals(self) -> None:
        "Total amount from the lines, change from cash, discount and total"
        model = self.ui.tableViewDetails.model()
        total = sum(Decimal(str(model.index(r, ordd.AMOUNT).data(Qt.ItemDataRole.EditRole) or 0))
                    for r in range(model.rowCount()))
        self.ui.doubleSpinBoxTotalAmount.setValue(float(total))
        if not self.ui.checkBoxElectronicPayment.isChecked():
            net = total - Decimal(str(self.ui.doubleSpinBoxDiscount.value()))
            change = max(Decimal(0), Decimal(str(self.ui.doubleSpinBoxCash.value())) - net)
            self.ui.doubleSpinBoxChange.setValue(float(change))

    @scriptMethod
    def new(self):
        "Orders are created by the order entry only"
        return

    @scriptMethod
    def save(self):
        "Save, then split the lines again by department; warn about items gone below zero stock"
        if not self.canSave():
            return
        self.commitPendingEdit()
        model = self.ui.tableViewDetails.model()
        if model.rowCount() == 0:
            QMessageBox.warning(self,
                                _tr('MessageDialog', "Warning"),
                                _tr('OrderArchive', "An order needs at least one line: delete the order instead"))
            return
        if any(model.index(r, ordd.ITEM).data(Qt.ItemDataRole.EditRole) is None for r in range(model.rowCount())):
            QMessageBox.warning(self,
                                _tr('MessageDialog', "Warning"),
                                _tr('OrderArchive', "Every line needs an item"))
            return
        order_id = self.model.data(self.model.index(0, ordh.ID), Qt.ItemDataRole.EditRole)
        super().save()
        if self.state == ev.EDIT:  # not saved, the error has been shown
            return
        with gui_exception_context(self, _tr('OrderArchive', 'Department split')):
            negative = rebuild_order_departments(order_id)
            if negative is not None:
                self.reload()  # new department rows, status and fulfillment date
            if negative:
                QMessageBox.warning(self,
                                    _tr('MessageDialog', "Warning"),
                                    _tr('OrderArchive', "Order saved, these items now have a negative stock:\n\n- {0}")
                                    .format("\n- ".join(negative)))

    @scriptMethod
    def delete(self):
        if not self.canDelete():   # no question for a delete that can not happen
            return
        if QMessageBox.question(self,
                                _tr('MessageDialog', "Question"),
                                _tr('OrderArchive', "Delete current order?"),
                                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No,  # butons
                                QMessageBox.StandardButton.No  # default botton
                                ) == QMessageBox.StandardButton.No:
            return
        super().delete()

    @scriptMethod
    def reload(self):
        super().reload()

    @scriptMethod
    def print(self):
        "Print order list"
        dialog = PrintDialog(self, 'ORDER_LIST')
        dialog.show()

    @scriptMethod
    def export(self) -> None:
        "The orders of the list in an xlsx file: headers, lines and department orders"
        ids = [r[ordi.ID] for r in self.indexModel.dataSet]
        limit = self.indexModel.limitCondition
        if limit and len(ids) >= limit and QMessageBox.question(
                self,
                _tr('MessageDialog', "Question"),
                _tr('OrderArchive', "The list holds only the first {} orders of the filter: "
                    "export them anyway?").format(limit),
                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No,
                QMessageBox.StandardButton.No) == QMessageBox.StandardButton.No:
            return
        file_name = xlsxFileName(self, self.tabName)
        if not file_name:
            return
        day_part, delivery, status = dict(dayPartMapping()), dict(deliveryType()), dict(orderStatus())
        order = [(_tr('Models', 'Event'), ct.TEXT),
                 (_tr('Models', 'Number'), ct.INT),
                 (_tr('Models', 'Stat. date'), ct.DATE),
                 (_tr('Models', 'Lunch/Dinner'), ct.TEXT)]
        with gui_exception_context(self, _tr('Xlsx', 'Export')) as outcome:
            headers, lines, departments = order_export(ids)
            book = XlsxFile(file_name)
            book.table(_tr('Xlsx', 'Orders'),
                       [(_tr('Models', 'Event'), ct.TEXT),
                        (_tr('Models', 'Number'), ct.INT),
                        (_tr('Models', 'Date/time'), ct.DATETIME),
                        (_tr('Models', 'Stat. date'), ct.DATE),
                        (_tr('Models', 'Lunch/Dinner'), ct.TEXT),
                        (_tr('Models', 'Cash desk'), ct.TEXT),
                        (_tr('Models', 'Delivery'), ct.TEXT),
                        (_tr('Models', 'EP'), ct.BOOL),
                        (_tr('Models', 'WO'), ct.BOOL),
                        (_tr('Models', 'Table'), ct.TEXT),
                        (_tr('Models', 'Customer name'), ct.TEXT),
                        (_tr('Models', 'Customer contact'), ct.TEXT),
                        (_tr('Models', 'Covers'), ct.INT),
                        (_tr('Models', 'Total amount'), ct.AMOUNT),
                        (_tr('Models', 'Discount'), ct.AMOUNT),
                        (_tr('Models', 'Cash'), ct.AMOUNT),
                        (_tr('Models', 'Change'), ct.AMOUNT),
                        (_tr('Models', 'Status'), ct.TEXT),
                        (_tr('Models', 'Fulfillment date'), ct.DATETIME),
                        (_tr('Models', 'User Ins'), ct.TEXT),
                        (_tr('Models', 'Date Ins'), ct.DATETIME),
                        (_tr('Models', 'User Update'), ct.TEXT),
                        (_tr('Models', 'Date Update'), ct.DATETIME)],
                       (r[:4] + (day_part.get(r[4], r[4]), r[5], delivery.get(r[6], r[6])) + r[7:17]
                        + (status.get(r[17], r[17]),) + r[18:] for r in headers))
            book.table(_tr('Xlsx', 'Order lines'),
                       order + [(_tr('Models', 'Item'), ct.TEXT),
                                (_tr('Models', 'Variants'), ct.TEXT),
                                (_tr('Models', 'Quantity'), ct.QUANTITY),
                                (_tr('Models', 'Price'), ct.PRICE),
                                (_tr('Models', 'Amount'), ct.AMOUNT)],
                       (r[:3] + (day_part.get(r[3], r[3]),) + r[4:] for r in lines))
            book.table(_tr('Xlsx', 'Department orders'),
                       order + [(_tr('Models', 'Department'), ct.TEXT),
                                (_tr('Models', 'Note'), ct.TEXT),
                                (_tr('Models', 'Other departments'), ct.TEXT),
                                (_tr('Models', 'Barcode'), ct.TEXT),
                                (_tr('Models', 'Fulfillment date'), ct.DATETIME)],
                       (r[:3] + (day_part.get(r[3], r[3]),) + r[4:] for r in departments))
            book.close()
        if outcome.ok:
            xlsxDone(self, file_name)

    @scriptMethod
    def reprint(self, checked=False):
        "Print again the selected order copy"
        current_row = self.mapper.currentIndex()
        if current_row < 0:
            return
        no_print = True
        # PRINT ORDER
        setting = Settings()
        # get order id
        ti = self.model.data(self.model.index(self.mapper.currentIndex(), ordh.ID))
        # customer copy
        if self.ui.checkBoxPrintCustomerCopy.isChecked():
            with report_exception_context(self):
                printOrderReport(pc.CUSTOMER, None, ti)
            self.ui.checkBoxPrintCustomerCopy.setChecked(False)
            no_print = False
        # covers copy
        if self.ui.checkBoxPrintCoverCopy.isChecked():
            # no covers: skip this copy, the department copies still print
            if self.ui.spinBoxCovers.value() == 0:
                QMessageBox.information(self,
                                        _tr('MessageDialog', "Information"),
                                        _tr('OrderArchive', "No covers, no print required"))
            else:
                with report_exception_context(self):
                    printOrderReport(pc.COVER, None, ti)
            self.ui.checkBoxPrintCoverCopy.setChecked(False)
            no_print = False
        # departments copies
        if setting['print_department_copy']:
            for i in self.depCopy:
                if self.depCopy[i].isChecked():
                    with report_exception_context(self):
                        printOrderReport(pc.DEPARTMENT, i, ti)
                    self.depCopy[i].setChecked(False)
                    no_print = False
        # nothing selected
        if no_print:
            QMessageBox.information(self,
                                    _tr('MessageDialog', "Information"),
                                    _tr('OrderArchive', "No print has been selected"))
            
