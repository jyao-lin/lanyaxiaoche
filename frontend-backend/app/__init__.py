"""聊天室后端（前后端课程作业）。

分层：
    models.py      数据结构与常量
    service.py     业务规则（校验、撤回）
    repository.py  SQLite 读写
    main.py        接口与实时连接

这样分层的原因：规则只写一次，界面/协议/存储换了都不用改规则。
"""
