# -*- coding: utf-8 -*-

################################################################################
## Form generated from reading UI file 'SalesAnalysisWidget.ui'
##
## Created by: Qt User Interface Compiler version 6.12.1
##
## WARNING! All changes made in this file will be lost when recompiling UI file!
################################################################################

from PySide6.QtCore import (QCoreApplication, QDate, QDateTime, QLocale,
    QMetaObject, QObject, QPoint, QRect,
    QSize, QTime, QUrl, Qt)
from PySide6.QtGui import (QBrush, QColor, QConicalGradient, QCursor,
    QFont, QFontDatabase, QGradient, QIcon,
    QImage, QKeySequence, QLinearGradient, QPainter,
    QPalette, QPixmap, QRadialGradient, QTransform)
from PySide6.QtWidgets import (QApplication, QComboBox, QGroupBox, QHBoxLayout,
    QHeaderView, QLabel, QLineEdit, QPushButton,
    QSizePolicy, QSpacerItem, QVBoxLayout, QWidget)

from App.Widget.Control import CheckableComboBox
from App.Widget.View import EnhancedTreeView

class Ui_SalesAnalysisWidget(object):
    def setupUi(self, SalesAnalysisWidget):
        if not SalesAnalysisWidget.objectName():
            SalesAnalysisWidget.setObjectName(u"SalesAnalysisWidget")
        SalesAnalysisWidget.resize(900, 600)
        self.verticalLayout = QVBoxLayout(SalesAnalysisWidget)
        self.verticalLayout.setObjectName(u"verticalLayout")
        self.horizontalLayoutOptions = QHBoxLayout()
        self.horizontalLayoutOptions.setObjectName(u"horizontalLayoutOptions")
        self.groupBoxEvent = QGroupBox(SalesAnalysisWidget)
        self.groupBoxEvent.setObjectName(u"groupBoxEvent")
        self.horizontalLayoutEvent = QHBoxLayout(self.groupBoxEvent)
        self.horizontalLayoutEvent.setObjectName(u"horizontalLayoutEvent")
        self.comboBoxEvent = CheckableComboBox(self.groupBoxEvent)
        self.comboBoxEvent.setObjectName(u"comboBoxEvent")
        self.comboBoxEvent.setMinimumSize(QSize(220, 0))

        self.horizontalLayoutEvent.addWidget(self.comboBoxEvent)


        self.horizontalLayoutOptions.addWidget(self.groupBoxEvent)

        self.groupBoxLevels = QGroupBox(SalesAnalysisWidget)
        self.groupBoxLevels.setObjectName(u"groupBoxLevels")
        self.horizontalLayoutLevels = QHBoxLayout(self.groupBoxLevels)
        self.horizontalLayoutLevels.setObjectName(u"horizontalLayoutLevels")
        self.comboBoxLevel1 = QComboBox(self.groupBoxLevels)
        self.comboBoxLevel1.setObjectName(u"comboBoxLevel1")

        self.horizontalLayoutLevels.addWidget(self.comboBoxLevel1)

        self.comboBoxLevel2 = QComboBox(self.groupBoxLevels)
        self.comboBoxLevel2.setObjectName(u"comboBoxLevel2")

        self.horizontalLayoutLevels.addWidget(self.comboBoxLevel2)

        self.comboBoxLevel3 = QComboBox(self.groupBoxLevels)
        self.comboBoxLevel3.setObjectName(u"comboBoxLevel3")

        self.horizontalLayoutLevels.addWidget(self.comboBoxLevel3)

        self.comboBoxLevel4 = QComboBox(self.groupBoxLevels)
        self.comboBoxLevel4.setObjectName(u"comboBoxLevel4")

        self.horizontalLayoutLevels.addWidget(self.comboBoxLevel4)

        self.comboBoxLevel5 = QComboBox(self.groupBoxLevels)
        self.comboBoxLevel5.setObjectName(u"comboBoxLevel5")

        self.horizontalLayoutLevels.addWidget(self.comboBoxLevel5)


        self.horizontalLayoutOptions.addWidget(self.groupBoxLevels)

        self.horizontalSpacerOptions = QSpacerItem(40, 20, QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Minimum)

        self.horizontalLayoutOptions.addItem(self.horizontalSpacerOptions)


        self.verticalLayout.addLayout(self.horizontalLayoutOptions)

        self.treeView = EnhancedTreeView(SalesAnalysisWidget)
        self.treeView.setObjectName(u"treeView")

        self.verticalLayout.addWidget(self.treeView)

        self.horizontalLayoutBottom = QHBoxLayout()
        self.horizontalLayoutBottom.setObjectName(u"horizontalLayoutBottom")
        self.pushButtonExpand = QPushButton(SalesAnalysisWidget)
        self.pushButtonExpand.setObjectName(u"pushButtonExpand")

        self.horizontalLayoutBottom.addWidget(self.pushButtonExpand)

        self.pushButtonCollapse = QPushButton(SalesAnalysisWidget)
        self.pushButtonCollapse.setObjectName(u"pushButtonCollapse")

        self.horizontalLayoutBottom.addWidget(self.pushButtonCollapse)

        self.horizontalSpacerBottom = QSpacerItem(40, 20, QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Minimum)

        self.horizontalLayoutBottom.addItem(self.horizontalSpacerBottom)

        self.label = QLabel(SalesAnalysisWidget)
        self.label.setObjectName(u"label")

        self.horizontalLayoutBottom.addWidget(self.label)

        self.lineEditTotalQuantity = QLineEdit(SalesAnalysisWidget)
        self.lineEditTotalQuantity.setObjectName(u"lineEditTotalQuantity")
        sizePolicy = QSizePolicy(QSizePolicy.Policy.Preferred, QSizePolicy.Policy.Fixed)
        sizePolicy.setHorizontalStretch(0)
        sizePolicy.setVerticalStretch(0)
        sizePolicy.setHeightForWidth(self.lineEditTotalQuantity.sizePolicy().hasHeightForWidth())
        self.lineEditTotalQuantity.setSizePolicy(sizePolicy)
        self.lineEditTotalQuantity.setFrame(True)
        self.lineEditTotalQuantity.setAlignment(Qt.AlignmentFlag.AlignRight|Qt.AlignmentFlag.AlignVCenter)
        self.lineEditTotalQuantity.setReadOnly(True)

        self.horizontalLayoutBottom.addWidget(self.lineEditTotalQuantity)

        self.label_2 = QLabel(SalesAnalysisWidget)
        self.label_2.setObjectName(u"label_2")

        self.horizontalLayoutBottom.addWidget(self.label_2)

        self.lineEditTotalAmount = QLineEdit(SalesAnalysisWidget)
        self.lineEditTotalAmount.setObjectName(u"lineEditTotalAmount")
        sizePolicy.setHeightForWidth(self.lineEditTotalAmount.sizePolicy().hasHeightForWidth())
        self.lineEditTotalAmount.setSizePolicy(sizePolicy)
        self.lineEditTotalAmount.setAlignment(Qt.AlignmentFlag.AlignRight|Qt.AlignmentFlag.AlignVCenter)
        self.lineEditTotalAmount.setReadOnly(True)

        self.horizontalLayoutBottom.addWidget(self.lineEditTotalAmount)


        self.verticalLayout.addLayout(self.horizontalLayoutBottom)

        QWidget.setTabOrder(self.comboBoxEvent, self.comboBoxLevel1)
        QWidget.setTabOrder(self.comboBoxLevel1, self.comboBoxLevel2)
        QWidget.setTabOrder(self.comboBoxLevel2, self.comboBoxLevel3)
        QWidget.setTabOrder(self.comboBoxLevel3, self.comboBoxLevel4)
        QWidget.setTabOrder(self.comboBoxLevel4, self.comboBoxLevel5)
        QWidget.setTabOrder(self.comboBoxLevel5, self.treeView)
        QWidget.setTabOrder(self.treeView, self.pushButtonExpand)
        QWidget.setTabOrder(self.pushButtonExpand, self.pushButtonCollapse)
        QWidget.setTabOrder(self.pushButtonCollapse, self.lineEditTotalQuantity)
        QWidget.setTabOrder(self.lineEditTotalQuantity, self.lineEditTotalAmount)

        self.retranslateUi(SalesAnalysisWidget)

        QMetaObject.connectSlotsByName(SalesAnalysisWidget)
    # setupUi

    def retranslateUi(self, SalesAnalysisWidget):
        SalesAnalysisWidget.setWindowTitle(QCoreApplication.translate("SalesAnalysisWidget", u"Sales analysis", None))
        self.groupBoxEvent.setTitle(QCoreApplication.translate("SalesAnalysisWidget", u"Event", None))
        self.groupBoxLevels.setTitle(QCoreApplication.translate("SalesAnalysisWidget", u"Grouping levels", None))
        self.pushButtonExpand.setText(QCoreApplication.translate("SalesAnalysisWidget", u"Expand all", None))
        self.pushButtonCollapse.setText(QCoreApplication.translate("SalesAnalysisWidget", u"Collapse all", None))
        self.label.setText(QCoreApplication.translate("SalesAnalysisWidget", u"Total quantity:", None))
        self.label_2.setText(QCoreApplication.translate("SalesAnalysisWidget", u"Total amount:", None))
    # retranslateUi

