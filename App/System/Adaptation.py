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

"""Customization

Import/export of report, itemview and sort-filter customizations

"""

# standard library
import logging

# PySide6
from PySide6.QtCore import QDir
from PySide6.QtCore import QFileInfo
from PySide6.QtCore import QSettings
from PySide6.QtGui import QAction
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QDialogButtonBox
from PySide6.QtWidgets import QDialog
from PySide6.QtWidgets import QFileDialog
from PySide6.QtWidgets import QMessageBox

# application modules
from App import session
from App.Common.L10n import _tr
from App.Common.ExceptionHandler import gui_exception_context
from App.Common.Gui import wait_cursor_context
from App.Database.Exceptions import PyAppDBError
from App.Database.Adaptation import AdaptationFileError
from App.Database.Adaptation import export_adaptations
from App.Database.Adaptation import import_adaptations
from App.Database.Adaptation import clear_adaptations
from App.Ui.AdaptationsDialog import Ui_AdaptationsDialog
from App.System.Help import addHelpAction


# logger
logger = logging.getLogger(__name__)

# the files of the adaptations: the JSON export files and the old .psa files
FILE_FILTER = 'pySagra Adaptation File (*.json *.psa);;All files (*.*)'


def adaptation(action: QAction, checked: bool = False) -> None:
    "Show adaptation dialog"
    logger.info('Starting adaptation dialog')
    mw = session['mainwin']
    title = action.text()
    icon = action.icon()
    auth = action.data()
    auth = action.data()
    if not auth[2]: # no execute permission
        QMessageBox.warning(
            mw,
            _tr('MessageDialog', "Warning"),
            _tr('CashDesk', 'No access right to this function')
        )
        return
    dialog = AdaptationsDialog(mw, title, icon, auth)
    dialog.show()
    logger.info('Adaptation dialog shown')


class AdaptationsDialog(QDialog):
    """Adaptations dialog for import/export and clear of 
    report, itemview and sort-filter adaptations"""

    def __init__(self, parent: QWidget, title: str, icon: QIcon, auth: str) -> None:
        super().__init__(parent)
        self.ui = Ui_AdaptationsDialog()
        self.ui.setupUi(self)
        addHelpAction(self, "help/adaptation_dialog.html")
        self.setWindowTitle(title)
        self.ui.labelIcon.setPixmap(icon.pixmap(100))
        # signal/slot
        self.ui.pushButtonExport.clicked.connect(self.exportAdaptations)
        self.ui.pushButtonImport.clicked.connect(self.importAdaptations)
        self.ui.pushButtonClear.clicked.connect(self.clearAdaptations)
        # default button
        self.ui.buttonBox.button(QDialogButtonBox.StandardButton.Close).setDefault(True)
                

    def adaptationTypes(self) -> list[str]:
        "The adaptation types checked, after a warning if there are none"
        types = []
        if self.ui.checkBoxItemView.isChecked():
            types.append('I')
        if self.ui.checkBoxSortFilter.isChecked():
            types.append('S')
        if self.ui.checkBoxReport.isChecked():
            types.append('R')
        if not types:
            QMessageBox.warning(
                self,
                _tr('MessageDialog', "Warning"),
                _tr('Adaptations', 'No adaptation type selected')
            )
        return types

    def exportAdaptations(self) -> None:
        "Export the adaptations of the checked types to a JSON file"
        types = self.adaptationTypes()
        if not types:
            return
        st = QSettings()
        path = st.value("Adaptations/PathExportAdaptations", QDir.current().path(), type=str)
        # the file dialog asks itself before overwriting a file
        fileName, _ = QFileDialog.getSaveFileName(
            self,
            caption=_tr('Adaptations', "Select the file name to save"),
            dir=f"{path}/adaptations.json",
            filter=FILE_FILTER
        )
        # ---  WORKAROUND FOR MACOS ---
        self.raise_()
        self.activateWindow()
        if fileName == "":
            return
        with gui_exception_context(self, _tr('Adaptations', 'Export adaptations')) as outcome:
            text = export_adaptations(types)
            with open(fileName, 'w', encoding='utf-8') as f:
                f.write(text)
            st.setValue("Adaptations/PathExportAdaptations", QFileInfo(fileName).path())
        if outcome.ok:
            QMessageBox.information(
                self,
                _tr('MessageDialog', 'Information'),
                _tr('Adaptations', 'Export completed successfully')
            )

    def importAdaptations(self) -> None:
        "Import the adaptations of the checked types from a JSON file, or an old .psa file"
        types = self.adaptationTypes()
        if not types:
            return
        st = QSettings()
        path = st.value("Adaptations/PathExportAdaptations", QDir.current().path(), type=str)
        fileName, _ = QFileDialog.getOpenFileName(
            self,
            caption=_tr('Adaptations', "Select the file name to load"),
            dir=str(path),
            filter=FILE_FILTER
        )
        # ---  WORKAROUND FOR MACOS ---
        self.raise_()
        self.activateWindow()
        if fileName == "":
            return
        try:
            with open(fileName, 'r', encoding='utf-8') as f:
                text = f.read()
            # one transaction: the file is imported entirely or not at all
            with wait_cursor_context():
                count = import_adaptations(text, types)
        except (OSError, UnicodeDecodeError, AdaptationFileError, PyAppDBError) as er:
            QMessageBox.critical(
                self,
                _tr('MessageDialog', 'Critical'),
                _tr('Adaptations', 'Import of {0} failed:\n{1}').format(fileName, er)
            )
            return
        st.setValue("Adaptations/PathExportAdaptations", QFileInfo(fileName).path())
        QMessageBox.information(
            self,
            _tr('MessageDialog', 'Information'),
            _tr('Adaptations', '{0} adaptations imported').format(count)
        )

    def clearAdaptations(self) -> None:
        "Delete the adaptations of the checked types, except the system ones"
        types = self.adaptationTypes()
        if not types:
            return
        if QMessageBox.question(
            self,
            _tr('MessageDialog', 'Question'),
            _tr('Adaptations', 'Adaptations will be cleared, continue?'),
            QMessageBox.StandardButton.Yes|QMessageBox.StandardButton.No,  # butons
            QMessageBox.StandardButton.No  # default botton
            ) == QMessageBox.StandardButton.No:
            return
        with gui_exception_context(self, _tr('Adaptations', "Clear adaptations")) as outcome:
            clear_adaptations(types)
        if outcome.ok:
            QMessageBox.information(
                self,
                _tr('MessageDialog', 'Information'),
                _tr('Adaptations', 'Adaptations deleted')
            )
