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

"""Forms

This module contains custom form objects, used for data entry management, 
with a master/detail behavior. The main form is linked to a model and
secondary forms are linked to the main form by a relation.

"""

# standard library
from enum import IntEnum

# PySide6
from PySide6.QtCore import Qt
from PySide6.QtGui import QCloseEvent
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QMessageBox
from PySide6.QtWidgets import QDataWidgetMapper
from PySide6.QtWidgets import QAbstractItemView
from PySide6.QtWidgets import QTableView
from PySide6.QtWidgets import QApplication

# application modules
from App import session
from App.Common.L10n import _tr
from App.Common.Gui import wait_cursor_context
from App.Common.ExceptionHandler import gui_exception_context
from App.Database import SYSFIELD
from App.Database.Connect import appconn
from App.Database.AbstractModels.TableModel import QueryModel
from App.Database.AbstractModels.TableModel import TableModel
from App.Widget.Control import DataWidgetMapper
from App.Widget.Dialog import SortFilterDialog
from App.Widget.Dialog import EventFilterDialog



# edit status
class es(IntEnum):
    NEW      = 0 
    SAVE     = 1 
    DELETE   = 2
    RELOAD   = 3 
    FIRST    = 4 
    PREVIOUS = 5 
    NEXT     = 6 
    LAST     = 7
    FILTER   = 8 
    CHANGE   = 9
    REPORT   = 10 
    EXPORT   = 11

# default attributes for view/edit status
EDVIEW = True, False, True, True # new, save, delete, reload
EDEDIT = False, True, False, True # new, save, delete, reload

# edit or view
class ev(IntEnum):
    VIEW = 0
    EDIT = 1
    
# view type
class vw(IntEnum):
    FORM = 0
    GRID = 1


class BaseFormManager[T](QWidget):
    """Common part of FormManager, FormIndexManager and FormViewManager.

    Subclasses must implement:
    - position(): (current, total), current is 1 based, <= 0 if no current record
    - goto(row):  move to a zero based row
    and may override limit() and extraStatus().
    """

    def __init__(self, parent: QWidget, auth: tuple) -> None:
        super().__init__(parent)
        self.setAttribute(Qt.WidgetAttribute.WA_DeleteOnClose)
        self.ui: T # The type will be decided by the subclass
        # subclass must define available status, default: nothing is available
        # 12 boolean values:
        # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
        # FILTER, CHANGE, REPORT, EXPORT
        self.availableStatus = (False,) * 12
        self.model: QueryModel|TableModel # main form model
        self.detailRelations: list = []  # detail relation list
        self.state = ev.VIEW # initial state
        self.reloadConfirmation = True  # ask confirmation on reload
        self.repr = 'Generic form manager'
        self.read_perm, self.write_perm, self.execute_perm = auth
        # how system records (SYSFIELD true) are protected whatever the rights of the user:
        # 'readonly' no save and no delete, 'undeletable' no delete, None not protected
        self.systemRecords: str | None = 'readonly'
        # the same protections set by a form for its own reasons, new() clears them
        self.recordReadOnly = False      # no save, no delete
        self.recordUndeletable = False   # can be changed, not deleted
        self._is_navigating = False  # True while the form loads a record: changes are not user changes
        self.sortFilterDialog: SortFilterDialog | EventFilterDialog | None = None
        # messages for the user on save and delete errors, by constraint name or SQLSTATE code
        # ex. {'23503': _tr('Item', 'The item has been used, it can not be deleted')}
        self.errorMessages: dict[str, str] = {}

    def __repr__(self) -> str:
        return self.repr

    # ------------------------------------------------------------ to implement

    def position(self) -> tuple[int, int]:
        "Return (current, total), current is 1 based and <= 0 if there is no current record"
        raise NotImplementedError

    def goto(self, row: int) -> None:
        "Move to the zero based row"
        raise NotImplementedError

    def limit(self) -> int | None:
        "Max rows limit shown by the main window, only index forms have it"
        return None

    def extraStatus(self, status: list[bool], total: int) -> None:
        "Hook for subclasses to adjust the status list in place"

    # ------------------------------------------------------------ models

    def addDetailRelation(self, relation, masterColumn, detailColumn) -> None:
        "Add linked models to detailRelations list"
        self.detailRelations.append((relation, masterColumn, detailColumn))
        if getattr(relation, 'isEditable', False) and hasattr(relation, 'userDataChanged'):
            relation.userDataChanged.connect(self.modelChanged)

    def modelChanged(self) -> None:
        "Update status and navigation on model changed by the user"
        if self._is_navigating or self.state == ev.EDIT:
            return
        self.state = ev.EDIT
        self.updateEditStatus()

    # ------------------------------------------------------------ status

    @staticmethod
    def _arrowStatus(current: int, total: int) -> tuple[bool, bool, bool, bool]:
        "(first, previous, next, last) availability"
        if total <= 1:
            return False, False, False, False
        first = current > 1
        last = current < total
        return first, first, last, last

    def recordRow(self) -> int:
        "Zero based row of the current record in the main model, < 0 if there is none"
        return self.position()[0] - 1

    def isSystemRecord(self) -> bool:
        "The current record has the system flag, if the model has the SYSFIELD column"
        columns = getattr(getattr(self, 'model', None), 'columns', None)
        if not isinstance(columns, (tuple, list)) or not columns:   # models without column definitions
            return False
        fields = [c[0] for c in columns]
        if SYSFIELD not in fields:
            return False
        row = self.recordRow()
        if row < 0:
            return False
        return bool(self.model.index(row, fields.index(SYSFIELD)).data(Qt.ItemDataRole.EditRole))

    def _protection(self) -> tuple[bool, bool]:
        "(read only, undeletable) for the current record"
        system = bool(self.systemRecords) and self.isSystemRecord()
        readOnly = self.recordReadOnly or (system and self.systemRecords == 'readonly')
        undeletable = self.recordUndeletable or (system and self.systemRecords == 'undeletable')
        return readOnly, undeletable

    def canSave(self) -> bool:
        "The user has the write right and the current record can be changed"
        readOnly, _ = self._protection()
        return self.write_perm and not readOnly

    def canDelete(self) -> bool:
        "The user has the write right and the current record can be deleted"
        readOnly, undeletable = self._protection()
        return self.write_perm and not (readOnly or undeletable)

    def updateEditStatus(self) -> None:
        "Update main window edit status based on current record and state"
        if not getattr(self, 'model', None):
            return
        current, total = self.position()
        if current > total:  # this can happen on reload
            current = total
        if self.state == ev.EDIT:
            # don't allow navigation while editing
            currentStatus = EDEDIT + (False,) * 4 + (False, True, True, True)
        else:
            currentStatus = EDVIEW + self._arrowStatus(current, total) + (True, True, True, True)
        # filter available status
        status = [i and j for i, j in zip(currentStatus, self.availableStatus)]
        # disable Delete if no record
        if self.state != ev.EDIT and self.availableStatus[es.DELETE]:
            status[es.DELETE] = total > 0
        # disable unavailable actions for Read only auth and protected records
        if not self.write_perm:
            status[es.NEW] = False
        if not self.canSave():
            status[es.SAVE] = False
        if not self.canDelete():
            status[es.DELETE] = False
        self.extraStatus(status, total)
        session['mainwin'].updateEditStatus(status, current, total, self.limit())

    # ------------------------------------------------------------ navigation

    def toFirst(self) -> None:
        current, total = self.position()
        if total > 0:
            self.goto(0)

    def toPrevious(self) -> None:
        current, total = self.position()
        if current > 1:
            self.goto(current - 2)

    def toNext(self) -> None:
        current, total = self.position()
        if current < total:
            self.goto(max(current, 0))   # with no current record goes to the first

    def toLast(self) -> None:
        current, total = self.position()
        if total > 0:
            self.goto(total - 1)

    # ------------------------------------------------------------ filters and view

    def applySortFilter(self) -> None:
        if self.sortFilterDialog is not None and hasattr(self.sortFilterDialog, 'applySortFilter'):
            self.sortFilterDialog.applySortFilter()

    def setFilters(self) -> None:
        "Open filter dialog"
        if self.sortFilterDialog is not None:
            self.sortFilterDialog.show()

    def changeView(self) -> None:
        "Move from and to form/grid view"
        if not hasattr(self.ui, 'stackedWidget'):
            return
        if self.ui.stackedWidget.currentIndex() == vw.FORM:
            self.ui.stackedWidget.setCurrentIndex(vw.GRID)
        else:
            self.ui.stackedWidget.setCurrentIndex(vw.FORM)
            
    def commitPendingEdit(self) -> None:
        """Close the editor that has the focus, so its value reaches the model.
        Toolbar buttons and shortcuts do not take the focus from the editor"""
        active_widget = QApplication.focusWidget()
        if active_widget:
            active_widget.clearFocus()

    def save(self) -> None:
        "Save data to db, implemented by subclasses"
        raise NotImplementedError

    def new(self) -> None:
        "Create new record, implemented by subclasses"
        raise NotImplementedError

    def delete(self) -> None:
        "Delete record, implemented by subclasses"
        raise NotImplementedError

    def reload(self) -> None:
        "Reload data from db, implemented by subclasses"
        raise NotImplementedError

    # ------------------------------------------------------------ closing

    def closeEvent(self, event: QCloseEvent) -> None:
        "Close the form, ask confirmation if dirty"
        if self.state == ev.EDIT and self.write_perm:
            result = QMessageBox.question(
                self,
                _tr("MessageDialog", "Question"),
                _tr("Form", "The data has been modified, save ?"),
                QMessageBox.StandardButton.Yes|
                QMessageBox.StandardButton.No|
                QMessageBox.StandardButton.Cancel
            )
            match result:
                case QMessageBox.StandardButton.Cancel:
                    event.ignore()
                    return
                case QMessageBox.StandardButton.Yes:
                    self.save()
                    if self.state == ev.EDIT:   # save failed: stay open, keep the changes
                        event.ignore()
                        return
                case QMessageBox.StandardButton.No:
                    self.state = ev.VIEW
                    self.updateEditStatus()
        event.accept()
        
        
class FormManager[T](BaseFormManager[T]):
    """Generic form manager container
    
    This container class manage the main form and secondary form in a
    master/detail behavior. The role of this class is:
    - drive user actions derived from edit actions
    - consider user authorizations (r/w or r/o form)
    - drive linked forms/grids
    """
    # T = The type will be decided by the subclass

    def __init__(self, parent: QWidget, auth: tuple) -> None:
        super().__init__(parent, auth)
        # mapper
        self.mapper = DataWidgetMapper(self)
        self.mapper.setSubmitPolicy(QDataWidgetMapper.SubmitPolicy.AutoSubmit)
        self.linkedMappers: list = [] # linked mapper list
        # mapper cursor changed update detail
        self.mapper.currentIndexChanged.connect(self.mapperIndexChanged)
    
    def setModel(self, model: QueryModel|TableModel) -> None:
        "Set the main form model"
        self.model = model
        self.mapper.setModel(self.model) # main form model
        # only for editable models
        if self.model.isEditable and hasattr(self.model, 'userDataChanged'):
            self.model.userDataChanged.connect(self.modelChanged)
        self.sortFilterDialog = SortFilterDialog(self.__class__.__name__, self.model, self)

    def addLinkedMapper(self, mapper: QDataWidgetMapper) -> None:
        "Add linked mapper"
        self.linkedMappers.append(mapper)

    def mapperIndexChanged(self, row: int) -> None:
        "Reload detail relations on main model index change"
        if row < 0 or not self.model:
            return
        # connecting form and tableview causes 2 time execution of this method
        with wait_cursor_context():
            if self.detailRelations:  # query model don't have primary key
                for relation, masterColumn, detailColumn in self.detailRelations:
                    value = self.model.data(self.model.index(row, masterColumn))
                    relation.filter(detailColumn, value)
            self.updateEditStatus()
        
    def new(self) -> None:
        "Create a new record on model"
        if not self.write_perm or not self.model.isEditable: 
            return
        self.recordReadOnly = self.recordUndeletable = False   # a new record is never protected
        # enable widget, in case it's disabled)
        if hasattr(self.ui, 'stackedWidget'):
            self.ui.stackedWidget.setEnabled(True)
            # move in the form view
            self.ui.stackedWidget.setCurrentIndex(vw.FORM)
        row = self.model.rowCount()
        if not self.model.insertRow(row):
            QMessageBox.critical(self,
                                 _tr("MessageDialog", "Critical"),
                                 _tr("Form", "Error inserting a new row"))
        self.state = ev.EDIT
        self.mapper.setCurrentIndex(row) # setCurrentIndex() imply updateEditStatus()
            
    def save(self) -> None:
        "Save data to db and commit"
        if not self.canSave():
            return
        self.commitPendingEdit()
        row = self.mapper.currentIndex()
        if not self.mapper.submit():
            QMessageBox.critical(self,
                                 _tr("MessageDialog", "Critical"), 
                                 _tr("Form", "Error on mapper submit"))
            self.mapper.setCurrentIndex(row)
            return
        # save the linked mappers and the detail relations
        with gui_exception_context(self, _tr("Form", "Error on model submit all"), self.errorMessages):
            if hasattr(self.model, 'submitAll'):
                self.model.submitAll()
            self.mapper.setCurrentIndex(row)
            for mapper in self.linkedMappers:
                mapper.submit()
            for relation, masterColumn, detailField in self.detailRelations:
                idx = self.model.index(row, masterColumn)
                value = self.model.data(idx) if idx.isValid() else None
                if hasattr(relation, 'submitAll'):
                    relation.submitAll(detailField, value)
            self.state = ev.VIEW
            self.mapper.setCurrentIndex(row)
                
    def delete(self) -> None:
        "Delete current record and commit"
        if not self.canDelete():
            return
        # delete the linked mappers and the detail relations, then the main model
        row = self.mapper.currentIndex()
        with gui_exception_context(self, _tr("Form", "model delete"), self.errorMessages) as outcome:
            # one transaction: a master that can not be deleted keeps its details
            with appconn.transaction():
                for relation, masterColumn, detailColumn in self.detailRelations:
                    if relation.rowCount() > 0:
                        relation.removeRows(0, relation.rowCount())
                        if hasattr(relation, 'submitAll'):
                            relation.submitAll()
                self.model.removeRow(row)
                if hasattr(self.model, 'submitAll'):
                    self.model.submitAll()
        if not outcome.ok:
            self.reload()  # the models must show again what the database has
            return
        row -= 1
        # call revert only if there are still records in the model
        if self.model.rowCount() > 0:
            self.mapper.revert()
        else:
            # visual cleaming on empty model
            self.mapper.clearMapping() 
        # riposition the mapper, index could be invalid if < 0 or > model.rowCount()
        self.state = ev.VIEW
        if row < 0: 
            self.updateEditStatus()
            return
        if row + 1 > self.model.rowCount(): 
            row = self.model.rowCount() - 1
        self.mapper.setCurrentIndex(row)

    def reload(self) -> None:
        "Undo pending changes and Reload data from db"
        row = self.mapper.currentIndex()
        with gui_exception_context(self, _tr('FormManager', 'Reload')):
            if hasattr(self.model, 'revertAll'):
                self.model.revertAll()  # also do a select()
        self.state = ev.VIEW
        # riposition the mapper, index could be invalid if < 0 or > model.rowCount()
        # invalid indexes don't emit currentIndexChanged so we must do a
        # manual updateEditStatus()
        if self.mapper.currentIndex() < 0 or self.model.rowCount() == 0: # invalid index/empty table
            self.mapper.toFirst()
            self.updateEditStatus()
            return
        if row + 1 > self.model.rowCount():  # index grater then records
            row = self.model.rowCount() - 1
        self.mapper.setCurrentIndex(row)  # setCurrentIndex() implies updateEditStatus()

    def position(self):
        return self.mapper.currentIndex() + 1, self.model.rowCount()

    def goto(self, row):
        with wait_cursor_context():
            self.mapper.setCurrentIndex(row)
            

class FormViewManager[T](BaseFormManager[T]): 
    """A simplified form manager container for only one tableview to manage, no mapper
    """

    def __init__(self, parent: QWidget, auth: tuple) -> None:
        super().__init__(parent, auth)
        self.view: QTableView|None = None # subclass must set this
        self._lastRow = 0
        
    def setModel(self, model: QueryModel|TableModel) -> None:
        "Set the main form model"
        self.model = model
        # used for isDirty method, only for editable models
        if self.model.isEditable and hasattr(self.model, 'userDataChanged'):
            self.model.userDataChanged.connect(self.modelChanged)
        self.sortFilterDialog = SortFilterDialog(self.__class__.__name__, self.model, self)
        
    def setView(self, view: QTableView) -> None:
        "Set the form view to manage and link the model to the view"
        self.view = view
        self.view.setModel(self.model)
        self.view.activateWindow()
        self.view.horizontalHeader().setSectionsMovable(True)
        self.view.setSortingEnabled(True)
        self.view.selectionModel().selectionChanged.connect(self.updateEditStatus)
        self.model.modelAboutToBeReset.connect(self._saveRow)
        self.model.modelReset.connect(self._restoreRow)
        if self.model.rowCount() > 0 and not self.view.currentIndex().isValid():
            self.view.selectRow(0)
        self.view.setFocus()
            
    def _saveRow(self) -> None:
        "Remember the current row before the model is reloaded"
        if self.view:
            idx = self.view.currentIndex()
            self._lastRow = idx.row() if idx.isValid() else 0

    def _restoreRow(self) -> None:
        "After a reload select the same row (or the first one) so the counter keeps working"
        if not self.view:
            return
        total = self.model.rowCount()
        if total == 0:
            self.updateEditStatus()
            return
        self.view.selectRow(self._lastRow if 0 <= self._lastRow < total else 0)
        
    def new(self) -> None:
        "Create a new record on model"
        if not self.write_perm:
            return
        if not self.view:
            return None
        if hasattr(self.view, 'add'):
            self.view.add()
        self.state = ev.EDIT

    def save(self) -> None:
        "Save data to db and commit"
        if not self.canSave():
            return
        if not self.model:
            return None
        self.commitPendingEdit()
        with gui_exception_context(self, _tr("Form", "Error on model submit all"), self.errorMessages):
            if hasattr(self.model, 'submitAll'):
                self.model.submitAll()
            # mapper repositioning
            self.state = ev.VIEW
            self.updateEditStatus()

    def delete(self) -> None:
        "Delete current record and commit"
        if not self.canDelete():
            return
        if not self.model:
            return
        if not self.view:
            return
        rows = self.view.selectionModel().selectedRows()
        row = rows[0].row() if rows else -1
        with gui_exception_context(self, _tr("Form", "Model submit all"), self.errorMessages) as outcome:
            if hasattr(self.view, 'remove'):
                self.view.remove()
            if hasattr(self.model, 'submitAll'):
                self.model.submitAll()
        if not outcome.ok:
            self.reload()
            if row >= 0:
                self.view.selectRow(row)
        self.state = ev.VIEW
        self.updateEditStatus()

    def reload(self) -> None:
        "Undo pending changes and Reload data from db"
        with gui_exception_context(self, _tr('FormViewManager', 'Reload')):
            if self.model and hasattr(self.model, 'revertAll'):
                self.model.revertAll() # also do a select()
        self.state = ev.VIEW
        self.updateEditStatus()

    def position(self):
        idx = self.view.selectionModel().currentIndex() if self.view else None
        return (idx.row() + 1 if idx and idx.isValid() else -1), self.model.rowCount()

    def goto(self, row):
        self.view.selectRow(row)
        

class FormIndexManager[T](BaseFormManager[T]): 
    """Generic form manager container with index model
    This container class manage the main form and linked form in a
    master/detail behavior. The role of this class is:
    - drive user actions derived from edit actions
    - consider user authorizations (r/w or r/o form)
    - drive linked forms/grids
    Index model and main model are implicitly linked by the first column of both"""
    # ui: T # The type will be decided by the subclass

    def __init__(self, 
                 parent: QWidget,
                 auth: tuple
                 ) -> None:
        super().__init__(parent, auth)
        self.indexModel = QueryModel()
        self.repr = 'Generic form index manager'
        # index mapper
        self.indexMapper = QDataWidgetMapper(self)
        self.indexMapper.setSubmitPolicy(QDataWidgetMapper.SubmitPolicy.AutoSubmit)
        self.indexMapper.currentIndexChanged.connect(self.mapperIndexChanged)
        # form mapper
        self.mapper = DataWidgetMapper(self)
        self.mapper.setSubmitPolicy(QDataWidgetMapper.SubmitPolicy.AutoSubmit)
        # flag
        self._new = False

    def setModel(self, model: QueryModel | TableModel, indexModel: QueryModel) -> None:
        "Set the main form model and index model, index model can change from filter dialog"
        self.model = model
        self.indexModel = indexModel
        self.mapper.setModel(self.model) # main form model
        self.indexMapper.setModel(self.indexModel) # index model
        # used for isDirty method, only for editable models
        if self.model.isEditable and hasattr(self.model, 'userDataChanged'):
            self.model.userDataChanged.connect(self.modelChanged)
        self.sortFilterDialog = SortFilterDialog(self.__class__.__name__, self.indexModel, self)

    def setIndexView(self, view: QTableView) -> None:
        "Set index view"
        self.indexView = view
        self.indexView.setModel(self.indexModel) # set index model
        # map view to mapper and mapper to view
        self.indexView.selectionModel().currentRowChanged.connect(self.indexMapper.setCurrentModelIndex)
        self.indexMapper.currentIndexChanged.connect(self.indexView.selectRow)
        # read only view
        self.indexView.setEditTriggers(QAbstractItemView.EditTrigger.NoEditTriggers)
        self.indexView.activateWindow()
        self.indexView.horizontalHeader().setSectionsMovable(True)

    def mapperIndexChanged(self, index: int) -> None:
        "Reload form model and detail relations on mapper index change"
        # sanity checks
        if index < 0 or not self.indexModel or self.indexModel.rowCount() == 0:
            return
        # enable blocking to avoid false positives of changes to widgets
        self._is_navigating = True
        try:
            with gui_exception_context(self, _tr('FormIndexManager', 'Reloading data')):
                if not hasattr(self.model, 'filter'):
                    return
                # safe index recovery
                model_index = self.indexModel.index(index, 0)
                if not model_index.isValid():
                    return
                # filter the main model that have always only one row
                self.model.filter(0, model_index.data())    
                # synchronize the second mapper on the single record uploaded
                self.mapper.toFirst()
                # load detail relations
                if self.detailRelations:
                    current_row = self.mapper.currentIndex()
                    if current_row >= 0:
                        for relation, masterColumn, detailColumn in self.detailRelations:
                            idx_master = self.model.index(current_row, masterColumn)
                            if idx_master.isValid():
                                value = idx_master.data()
                                relation.filter(detailColumn, value)
                # update the main window status
                self.updateEditStatus()
        finally:
            # release the block in any case
            self._is_navigating = False

    def new(self) -> None:
        "Create a new record on model deleting the current one"
        if not self.write_perm or not self.model.isEditable:
            return
        self.recordReadOnly = self.recordUndeletable = False   # a new record is never protected
        self._new = True
        self._is_navigating = True
        try:
            if hasattr(self.ui, 'stackedWidget') and self.ui.stackedWidget:
                self.ui.stackedWidget.setEnabled(True)
                self.ui.stackedWidget.setCurrentIndex(vw.FORM)
            if hasattr(self.model, 'clearData'):
                self.model.clearData() 
            if not self.model.insertRow(0):
                QMessageBox.critical(self,
                                    _tr("MessageDialog", "Critical"),
                                    _tr("Form", "Error inserting a new row"))
                self._new = False
                return
            self.state = ev.EDIT
            self.mapper.toFirst() 
            for relation, masterColumn, detailColumn in self.detailRelations:
                relation.filter(detailColumn, None)
        finally:
            self._is_navigating = False
            self.updateEditStatus()

    def save(self) -> None:
        "Save data to db and commit"
        if not self.canSave():
            return
        self.commitPendingEdit()
        if not self.model.isEditable:
            return
        if not self.mapper.submit():
            QMessageBox.critical(
                self,
                _tr("MessageDialog", "Critical"),
                _tr("Form", "Error on mapper submit")
            )
            return
        with gui_exception_context(self, _tr("Form", "Master and detail model submit all"), self.errorMessages):
            # save the main model record
            if hasattr(self.model, 'submitAll'):
                self.model.submitAll()
            # save the detail records
            for relation, masterColumn, detailColumn in self.detailRelations:
                idx = self.model.index(0, masterColumn)
                value = idx.data() if idx.isValid() else None
                if hasattr(relation, 'submitAll'):
                    relation.submitAll(detailColumn, value)   
            self.reload()
            self._new = False
            self.state = ev.VIEW
            self.updateEditStatus()
            
    def delete(self) -> None:
        "Delete current record and commit. Resets the index mapper to the previous value -1"
        if not self.canDelete():
            return
        if not self.model.isEditable:
            return
        current_index = self.indexMapper.currentIndex()
        with gui_exception_context(self, _tr("Form", "Master and detail model delete"), self.errorMessages) as outcome:
            # one transaction: a master that can not be deleted keeps its details
            with appconn.transaction():
                for relation, masterColumn, detailColumn in self.detailRelations:
                    if relation.rowCount() > 0:
                        relation.removeRows(0, relation.rowCount())
                        if hasattr(relation, 'submitAll'): # sometimes relation i read only
                            relation.submitAll()
                self.model.removeRow(0)
                if hasattr(self.model, 'submitAll'):
                    self.model.submitAll()
        self.state = ev.VIEW
        self.reload()  # stays on the same record when it still exists
        if not outcome.ok:
            return
        new_indice = current_index - 1
        if new_indice < 0:
            new_indice = 0
        if self.indexModel and self.indexModel.rowCount() > 0:
            if new_indice >= self.indexModel.rowCount():
                new_indice = self.indexModel.rowCount() - 1
            self.indexMapper.setCurrentIndex(new_indice)
        else:
            self.indexMapper.toFirst()
            self.updateEditStatus()
    
    def reload(self) -> None:
        "Undo pending changes and Reload data from db. Automatically stays on the same or new record"
        if not self.indexModel: 
            return
        with wait_cursor_context():
            # DYNAMIC IDENTIFICATION OF THE PRIMARY KEY COLUMN
            # If it is not defined, we assume column 0 as the fallback.
            pk_col = getattr(self.model, 'pkColumn', 0)
            # PRIMARY KEY RECOVERY BEFORE REFRESH
            last_saved_key = None
            was_new_record = getattr(self, '_new', False)
            self._new = False 
            if was_new_record and self.model and self.model.rowCount() > 0:
                # in the new record (row 0 of the main model), we search in the correct key column
                last_saved_key = self.model.index(0, pk_col).data()
            elif self.indexMapper.currentIndex() >= 0:
                # in the index, we look for the key in the correct column
                last_saved_key = self.indexModel.index(self.indexMapper.currentIndex(), pk_col).data()
            currentIndex = self.indexMapper.currentIndex() 
            self.state = ev.VIEW
            with gui_exception_context(self, _tr("Form", "Form reload")):
                self.indexModel.revertAll()  # reruns the SQL select with filters and sorts
            crc = self.indexModel.rowCount()
            # SEQUENTIAL SEARCH ON THE REAL KEY COLUMN
            row_found = -1
            if last_saved_key is not None and crc > 0:
                for i in range(crc):
                    # compare the data on the correct pk_col column
                    valore_indice = self.indexModel.index(i, pk_col).data()
                    # we use str() for comparison so we are immune to type differences (e.g. integer vs. string)
                    if str(valore_indice) == str(last_saved_key):
                        row_found = i
                        break
            # REPOSITIONING THE MAPPER
            if crc == 0:  
                if hasattr(self.model, 'clearData'):
                    self.model.clearData()
                self.mapper.revert()
                self.updateEditStatus()
            elif row_found >= 0:
                self.indexMapper.setCurrentIndex(row_found)
            else:
                if currentIndex >= crc:
                    currentIndex = crc - 1
                if currentIndex < 0:
                    currentIndex = 0
                self.indexMapper.setCurrentIndex(currentIndex)    
            self.updateEditStatus()

    def setIndexModel(self, model: QueryModel) -> None:
        self.indexModel = model
        
    def position(self):
        return self.indexMapper.currentIndex() + 1, self.indexModel.rowCount()

    def recordRow(self):
        # the main model holds only the record selected in the index
        return self.mapper.currentIndex()

    def goto(self, row):
        self.indexMapper.setCurrentIndex(row)

    def limit(self):
        return self.indexModel.limitCondition

    def extraStatus(self, status, total):
        if self.state != ev.EDIT and self.availableStatus[es.DELETE] and hasattr(self.ui, 'stackedWidget'):
            self.ui.stackedWidget.setEnabled(total > 0)
