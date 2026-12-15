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

"""Menu

Management of application menu and menu items

"""

# standard library
from enum import IntEnum
import logging

# PySide6
from PySide6.QtCore import Qt
from PySide6.QtCore import QItemSelectionModel
from PySide6.QtCore import QModelIndex
from PySide6.QtGui import QAction
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QDialog
from PySide6.QtWidgets import QMessageBox

# application modules
from App import session
from App import currentIcon
from App.Common.L10n import _tr
from App.Common.ExceptionHandler import gui_exception_context
from App.Database.Models import MenuIndexModel
from App.Database.Models import MenuModel
from App.Database.Models import MenuItemTreeModel
from App.Widget.Delegate import ActionDelegate
from App.Widget.Form import FormIndexManager
from App.Ui.MenuWidget import Ui_MenuWidget
from App.Ui.DuplicateDialog import Ui_DuplicateDialog
from App.Database.Menu import duplicate_menu
from App.Database.Menu import system_codes
from App.Widget.Delegate import RelationDelegate
from App.Widget.Delegate import GenericDelegate


# logger
logger = logging.getLogger(__name__)


class mn(IntEnum):
    CODE        = 0
    DESCRIPTION = 1
    SYSTEM      = 2

class mt(IntEnum):
    PARENT          = 0
    CHILD           = 1 
    ITEMDESCRIPTION = 2
    SORTING         = 3
    NODETYPE        = 4
    ACTION          = 5

# node types: A=action, S=Separator, M=menu
def nodeType() -> list:
    return [('M', _tr('Menu', 'Menu')),
            ('A', _tr('Menu', 'Action')),
            ('S', _tr('Menu', 'Separator'))]


def menu(action: QAction, checked: bool = False) -> None:
    "Show/Edit menus"
    logger.info('Starting menus Form')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    auth = action.data()
    if not auth[0]: # no read permission
        QMessageBox.warning(
            mw,
            _tr('MessageDialog', "Warning"),
            _tr('CashDesk', 'No access right to this archive')
        )
        return
    mf = MenusForm(mw, title, auth)
    mf.applySortFilter()   # applies the default sort/filter, then reloads
    mw.addTab(title, mf)
    logger.info('Menus Form added to main window')


class DuplicateMenuDialog(QDialog):
    "Dialog box for duplicate the current selected profile"
    
    def __init__(self, parent: QWidget, menu: str) -> None:  # no parent for tabwidget widget pages
        super().__init__(parent)
        self.ui = Ui_DuplicateDialog()
        self.ui.setupUi(self)
        self.setWindowTitle(_tr('Menu', 'Duplicate menu'))
        self._fromMenu = menu

    def accept(self) -> None:
        "Duplicate menu"
        with gui_exception_context(self, _tr('Menu', 'Duplicate menu')) as outcome:
            duplicate_menu(self._fromMenu,
                           self.ui.lineEditCode.text(),
                           self.ui.lineEditDescription.text())
        if not outcome.ok:   # stay open: the code can be corrected
            return
        logger.info("On duplicate menu: operation completed successfully")
        QMessageBox.information(
            self,
            _tr('MessageDialog', "Information"),
            _tr('Menu', "Menu duplicated")
        )
        super().accept()


class MenusForm(FormIndexManager):
    "Form for menu management, showing menu list and menu items treeview for each menu"

    def __init__(self, parent: QWidget, title: str, auth: tuple) -> None: # no parent for tabwidget widget pages
        super().__init__(parent, auth)
        model = MenuModel()
        idxModel = MenuIndexModel()
        treeModel = MenuItemTreeModel()
        treeModel.select()
        self.setModel(model, idxModel)
        self.addDetailRelation(treeModel, 0, 0)
        self.tabName = title
        self.helpLink = "help/menu.html"
        # available status
        # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
        # FILTER, CHANGE, REPORT, EXPORT
        self.availableStatus = (True, True, True, True, True, True, True, True,
                                True, True, False, False)
        self.ui = Ui_MenuWidget()
        self.ui.setupUi(self)
        # icons for add/remove buttons
        self.ui.pushButtonAddChild.setIcon(currentIcon['edit_add_child'])
        self.ui.pushButtonAdd.setIcon(currentIcon['edit_add'])
        self.ui.pushButtonRemove.setIcon(currentIcon['edit_remove'])
        # index view
        self.setIndexView(self.ui.tableView)
        self.ui.tableView.setLayoutName('MenuIndex')
        self.ui.tableView.setItemDelegate(GenericDelegate(self))
        # mappings
        self.mapper.addMapping(self.ui.lineEditCode, mn.CODE)
        self.mapper.addMapping(self.ui.lineEditDescription, mn.DESCRIPTION)
        self.mapper.addMapping(self.ui.checkBoxSystem, mn.SYSTEM)
        # make system checkbox not user editable
        self.ui.checkBoxSystem.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
        self.ui.checkBoxSystem.setFocusPolicy(Qt.FocusPolicy.NoFocus)
        # menu item treeview
        self.ui.treeViewMenuItems.setModel(treeModel)
        self.ui.treeViewMenuItems.setLayoutName('MenuItems')
        self.ui.treeViewMenuItems.setItemDelegate(GenericDelegate(self))
        self.ui.treeViewMenuItems.setItemDelegateForColumn(mt.NODETYPE, RelationDelegate(self, nodeType))
        self.ui.treeViewMenuItems.setItemDelegateForColumn(mt.ACTION, ActionDelegate(self))
        # signal and slot
        self.ui.pushButtonDuplicate.clicked.connect(self.duplicate)
        self.ui.pushButtonAddChild.clicked.connect(self.addChild)
        self.ui.pushButtonAdd.clicked.connect(self.add)
        self.ui.pushButtonRemove.clicked.connect(self.remove)
        
    def addChild(self) -> None:
        "Add an item under the current one, as its first child"
        view = self.ui.treeViewMenuItems
        index = view.selectionModel().currentIndex()
        if index.isValid():
            index = index.sibling(index.row(), 0)
        self._insertItem(0, index)
        view.expand(index)

    def add(self) -> None:
        "Add an item after the current one, at the top level when nothing is selected"
        index = self.ui.treeViewMenuItems.selectionModel().currentIndex()
        if index.isValid():
            self._insertItem(index.row() + 1, index.parent())
        else:
            self._insertItem(self.ui.treeViewMenuItems.model().rowCount(), index)

    def _insertItem(self, row: int, parent: QModelIndex) -> None:
        "Insert an item with sorting after the previous one, then edit its code"
        model = self.ui.treeViewMenuItems.model()
        if model.isLocked(parent):
            self._lockedWarning()
            return
        if not model.insertRow(row, parent):
            return
        previous = model.index(row - 1, mt.SORTING, parent).data() if row > 0 else 0
        model.setData(model.index(row, mt.SORTING, parent), (previous or 0) + 1)
        model.setData(model.index(row, mt.NODETYPE, parent), 'A')
        child = model.index(row, mt.CHILD, parent)
        self.ui.treeViewMenuItems.selectionModel().setCurrentIndex(child, QItemSelectionModel.SelectionFlag.ClearAndSelect)
        self.ui.treeViewMenuItems.edit(child)

    def remove(self) -> None:
        "Remove the current item with its subitems"
        index = self.ui.treeViewMenuItems.selectionModel().currentIndex()
        if index.isValid():
            model = self.ui.treeViewMenuItems.model()
            if model.isLocked(index.parent()):
                self._lockedWarning()
                return
            model.removeRow(index.row(), index.parent())

    def _lockedWarning(self) -> None:
        "A submenu also used by a system menu can't change, here or anywhere"
        QMessageBox.information(
            self,
            _tr('MessageDialog', "Information"),
            _tr('Menu', "This submenu is also used by a system menu, it cannot be changed")
        )

    def mapperIndexChanged(self, row: int) -> None:
        "Make uneditable system menus"
        super().mapperIndexChanged(row)
        self._setSystem(self.ui.checkBoxSystem.isChecked())

    def _setSystem(self, system: bool) -> None:
        "Nothing of a system menu can be changed: code, description and items"
        self.ui.lineEditCode.setReadOnly(system)
        self.ui.lineEditDescription.setReadOnly(system)
        self.ui.treeViewMenuItems.model().isEditable = not system
        for button in (self.ui.pushButtonAddChild, self.ui.pushButtonAdd, self.ui.pushButtonRemove):
            button.setEnabled(not system)
            
    def delete(self) -> None:
        "Delete current menu"
        if self.ui.checkBoxSystem.isChecked():
            QMessageBox.information(
                self,
                _tr('MessageDialog', "Information"),
                _tr('Menu', "It is not possible to delete a system menu")
            )
            return
        scheme = self.ui.lineEditCode.text()
        description = self.ui.lineEditDescription.text()
        msg = _tr('Menu', "Are you sure you want to delete this menu?")
        if QMessageBox.question(
            self,
            _tr('MessageDialog', "Question"),
            f"{msg}\n{scheme} - {description}",
            QMessageBox.StandardButton.Yes|QMessageBox.StandardButton.No
            ) == QMessageBox.StandardButton.No:
            return
        super().delete()

    def new(self) -> None:
        "Inser a new menu"
        super().new()
        self._setSystem(False)   # a new menu is never a system one
        self.ui.lineEditCode.setEnabled(True)
        self.ui.lineEditCode.setFocus()

    def save(self) -> None:
        "Save data, set widgets to default state"
        self.ui.lineEditCode.setDisabled(True)
        super().save()

    def reload(self) -> None:
        "Reload data, set widgets to default state"
        self.ui.lineEditCode.setDisabled(True)
        # submenus also used by a system menu are read only in every menu
        self.ui.treeViewMenuItems.model().lockedCodes = system_codes()
        super().reload()
        
    def duplicate(self) -> None:
        "Duplicate the current menu"
        currentMenu = self.model.index(self.mapper.currentIndex(), mn.CODE).data()
        dlg = DuplicateMenuDialog(self, currentMenu)
        dlg.exec()
        self.reload()

