import React, { useEffect, useState } from 'react';

export default function App() {
  const [products, setProducts] = useState([]);
  const [stocks, setStocks] = useState({});
  const [orders, setOrders] = useState([]);
  const [health, setHealth] = useState({ catalog: '...', inventory: '...', orders: '...' });
  const [productId, setProductId] = useState(1);
  const [quantity, setQuantity] = useState(1);
  const [msg, setMsg] = useState('');

  const loadAll = async () => {
    try {
      const pRes = await fetch('/api/catalog/products');
      const pData = await pRes.json();
      setProducts(pData);
      if (pData.length > 0 && !productId) setProductId(pData[0].id);

      const stockMap = {};
      for (const p of pData) {
        const sRes = await fetch(`/api/inventory/stock/${p.id}`);
        if (sRes.ok) {
          const sData = await sRes.json();
          stockMap[p.id] = sData.quantity;
        }
      }
      setStocks(stockMap);

      const oRes = await fetch('/api/orders/orders');
      if (oRes.ok) setOrders(await oRes.json());
    } catch (e) {
      console.error(e);
    }

    const check = async (svc) => {
      try {
        const r = await fetch(`/api/${svc}/health`);
        return r.ok ? 'ok' : 'down';
      } catch {
        return 'down';
      }
    };
    setHealth({
      catalog: await check('catalog'),
      inventory: await check('inventory'),
      orders: await check('orders'),
    });
  };

  useEffect(() => {
    loadAll();
  }, []);

  const handleOrder = async (e) => {
    e.preventDefault();
    setMsg('');
    const res = await fetch('/api/orders/orders', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ productId: Number(productId), quantity: Number(quantity) }),
    });
    const data = await res.json();
    if (res.status === 201) {
      setMsg(`Order #${data.id} placed! Total: Rs. ${data.total}`);
      loadAll();
    } else {
      setMsg(`Error (${res.status}): ${data.error || 'Failed'}`);
    }
  };

  return (
    <div>
      <h1>ShopLite Store</h1>

      <div style={{ display: 'flex', gap: '1rem', padding: '0.75rem', background: '#e2e8f0', borderRadius: '8px', marginBottom: '1.5rem' }}>
        <strong>Service Health:</strong>
        <span>Catalog: <b>{health.catalog}</b></span>
        <span>Inventory: <b>{health.inventory}</b></span>
        <span>Orders: <b>{health.orders}</b></span>
      </div>

      <h2>Products & Live Stock</h2>
      <table border="1" cellPadding="8" style={{ width: '100%', borderCollapse: 'collapse', background: '#fff', marginBottom: '1.5rem' }}>
        <thead>
          <tr style={{ background: '#f1f5f9' }}>
            <th>ID</th><th>Product</th><th>Price</th><th>In Stock</th>
          </tr>
        </thead>
        <tbody>
          {products.map((p) => (
            <tr key={p.id}>
              <td>{p.id}</td>
              <td>{p.name}</td>
              <td>{p.price}</td>
              <td>{stocks[p.id] ?? '...'}</td>
            </tr>
          ))}
        </tbody>
      </table>

      <h2>Place New Order</h2>
      <form onSubmit={handleOrder} style={{ display: 'flex', gap: '0.75rem', alignItems: 'center', marginBottom: '1rem' }}>
        <select value={productId} onChange={(e) => setProductId(e.target.value)} style={{ padding: '0.5rem' }}>
          {products.map((p) => (
            <option key={p.id} value={p.id}>{p.name} ({p.price})</option>
          ))}
        </select>
        <input type="number" min="1" value={quantity} onChange={(e) => setQuantity(e.target.value)} style={{ padding: '0.5rem', width: '80px' }} />
        <button type="submit" style={{ padding: '0.5rem 1rem', background: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' }}>
          Buy Now
        </button>
      </form>
      {msg && <p style={{ fontWeight: 'bold' }}>{msg}</p>}

      <h2>Past Orders</h2>
      <table border="1" cellPadding="8" style={{ width: '100%', borderCollapse: 'collapse', background: '#fff' }}>
        <thead>
          <tr style={{ background: '#f1f5f9' }}>
            <th>Order ID</th><th>Product ID</th><th>Quantity</th><th>Total</th><th>Created At</th>
          </tr>
        </thead>
        <tbody>
          {orders.map((o) => (
            <tr key={o.id}>
              <td>{o.id}</td>
              <td>{o.productId}</td>
              <td>{o.quantity}</td>
              <td>{o.total}</td>
              <td>{o.createdAt}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
