{
    'name': 'Key System (1 Key = 1 HWID)',
    'version': '18.0.1.0.0',
    'category': 'Tools',
    'summary': 'Manajemen key lisensi dengan pengikatan HWID dan endpoint verifikasi untuk script Lua',
    'depends': ['base'],
    'data': [
        'security/ir.model.access.csv',
        'views/keysystem_views.xml',
    ],
    'installable': True,
    'application': True,
    'license': 'LGPL-3',
}
