import { useState } from "react";

function FlavorItem({ flavor, onAddToOrder }) {
  const [showDescription, setShowDescription] = useState(false);

  return (
    <div
      className="flavor-card"
      onMouseEnter={() => setShowDescription(true)}
      onMouseLeave={() => setShowDescription(false)}
    >
      <img src={flavor.image} alt={flavor.name} />
      <h3>{flavor.name}</h3>
      <p>
        <strong>Price:</strong> {flavor.price}
      </p>
      <button onClick={() => onAddToOrder(flavor)}>Add to Order</button>
      {showDescription && <p>{flavor.description}</p>}
    </div>
  );
}

export default FlavorItem;
