import json

from odoo import http
from odoo.http import request


class KeySystemController(http.Controller):

    def _read_json(self):
        try:
            data = json.loads(request.httprequest.get_data(as_text=True) or '{}')
        except ValueError:
            return None
        return data if isinstance(data, dict) else None

    @http.route('/api/verify', type='http', auth='public', methods=['POST'], csrf=False)
    def verify(self, **kw):
        data = self._read_json()
        if data is None:
            return request.make_json_response({'ok': False, 'reason': 'JSON tidak valid'}, status=400)
        status, payload = request.env['keysystem.key'].verify(
            data.get('key'), data.get('hwid'))
        return request.make_json_response(payload, status=status)

    @http.route('/api/status', type='http', auth='public', methods=['POST'], csrf=False)
    def status(self, **kw):
        data = self._read_json()
        if data is None:
            return request.make_json_response({'ok': False, 'reason': 'JSON tidak valid'}, status=400)
        status, payload = request.env['keysystem.key'].status(data.get('key'))
        return request.make_json_response(payload, status=status)
